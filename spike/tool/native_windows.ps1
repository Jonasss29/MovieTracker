# Clipboard history, capture protection and window position. Looks only for our
# own markers; other clipboard entries and the screenshot are never stored.
$ErrorActionPreference = 'Stop'
$spike = Split-Path -Parent $PSScriptRoot
$repo = Split-Path -Parent $spike
$app = Join-Path $repo '.test-artifacts\phase-1\win'
if (Test-Path $app) { Remove-Item -Recurse -Force $app }
New-Item -ItemType Directory -Force "$app\app-windows" | Out-Null
Copy-Item -Recurse "$spike\build\windows\x64\runner\Release\*" "$app\app-windows"

function Start-Task([string] $Task, [int] $Hold = 0) {
    Start-Process "$app\app-windows\movietracker_spike.exe" -ArgumentList "--task=$Task", "--hold=$Hold" -PassThru
}
function Show-Report([string] $Task) {
    "== $Task"
    Get-Content "$app\data\report-$Task.txt" -Encoding utf8 | Where-Object { $_ -notmatch ' (mode|os|dart): ' }
}

# --- Clipboard history -------------------------------------------------------
Add-Type -AssemblyName System.Runtime.WindowsRuntime, System.Windows.Forms, System.Drawing
$null = [Windows.ApplicationModel.DataTransfer.Clipboard, Windows.ApplicationModel.DataTransfer, ContentType = WindowsRuntime]
$asTask = [System.WindowsRuntimeSystemExtensions].GetMethods() | Where-Object {
    $_.Name -eq 'AsTask' -and $_.GetParameters().Count -eq 1 -and
    $_.GetParameters()[0].ParameterType.Name -eq 'IAsyncOperation`1'
}
function Wait-Async($Operation, [type] $Type) {
    $task = $asTask.MakeGenericMethod($Type).Invoke($null, @($Operation))
    $null = $task.Wait(5000)
    $task.Result
}
$before = Get-Clipboard -Raw -Format Text
foreach ($task in 'copy', 'copy-secret') {
    $null = (Start-Task $task).WaitForExit(20000)
    Show-Report $task
}
$history = Wait-Async ([Windows.ApplicationModel.DataTransfer.Clipboard]::GetHistoryItemsAsync()) ([Windows.ApplicationModel.DataTransfer.ClipboardHistoryItemsResult])
"history status: $($history.Status)"
$found = @{ 'spike-copy' = $false; 'spike-copy-secret' = $false }
foreach ($item in $history.Items) {
    if (-not $item.Content.Contains('Text')) { continue }
    $text = Wait-Async $item.Content.GetTextAsync() ([string])
    foreach ($name in @($found.Keys)) {
        if ($text -eq "https://example.org/$name") {
            $found[$name] = $true
            $null = [Windows.ApplicationModel.DataTransfer.Clipboard]::DeleteItemFromHistory($item)
        }
    }
}
"normal copy in history: $($found['spike-copy']) (expected True)"
"protected copy in history: $($found['spike-copy-secret']) (expected False)"
if ($before) { Set-Clipboard -Value $before }

# --- Capture protection ------------------------------------------------------
function Measure-Screen {
    $b = [System.Windows.Forms.Screen]::PrimaryScreen.Bounds
    $bmp = New-Object System.Drawing.Bitmap $b.Width, $b.Height
    $g = [System.Drawing.Graphics]::FromImage($bmp)
    $g.CopyFromScreen($b.Location, [System.Drawing.Point]::Empty, $b.Size)
    $all = 0; $hit = 0; $black = 0
    for ($x = 0; $x -lt $b.Width; $x += 16) {
        for ($y = 0; $y -lt $b.Height; $y += 16) {
            $all++
            $p = $bmp.GetPixel($x, $y)
            if ($p.R -gt 240 -and $p.G -lt 15 -and $p.B -gt 240) { $hit++ }
            if ($p.R + $p.G + $p.B -eq 0) { $black++ }
        }
    }
    $g.Dispose(); $bmp.Dispose()
    '{0:P1} window colour, {1:P1} black' -f ($hit / $all), ($black / $all)
}
foreach ($task in 'capture-off', 'capture-on') {
    $p = Start-Task $task 3
    Start-Sleep -Milliseconds 2300
    "${task}: screenshot shows $(Measure-Screen)"
    $null = $p.WaitForExit(20000)
    Show-Report $task
}

# --- Window position ---------------------------------------------------------
foreach ($task in 'window-save', 'window-check') {
    $null = (Start-Task $task).WaitForExit(20000)
    Show-Report $task
}
