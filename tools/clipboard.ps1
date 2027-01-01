# Looks from outside at what the app copies, for tools/lib/clipboard_check.dart.
# It must not get into the clipboard history of Windows. Puts text that was in
# the clipboard back afterwards and never shows it.
param(
    [Parameter(Mandatory)] [string] $AppFolder,
    [Parameter(Mandatory)] [string] $AppName,
    [Parameter(Mandatory)] [string] $DataDir,
    # What the app copies. Not written here, because PowerShell 5.1 would read
    # its characters wrongly.
    [Parameter(Mandatory)] [string] $Text
)
$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.Windows.Forms, System.Runtime.WindowsRuntime
$null = [Windows.ApplicationModel.DataTransfer.Clipboard, Windows.ApplicationModel.DataTransfer, ContentType = WindowsRuntime]
$clipboard = [System.Windows.Forms.Clipboard]
$history = [Windows.ApplicationModel.DataTransfer.Clipboard]
$hints = 'ExcludeClipboardContentFromMonitorProcessing', 'CanIncludeInClipboardHistory',
    'CanUploadToCloudClipboard'

function Wait-Until([scriptblock] $Condition, [int] $Seconds) {
    $limit = (Get-Date).AddSeconds($Seconds)
    while (-not (& $Condition)) {
        if ((Get-Date) -gt $limit) { return $false }
        Start-Sleep -Milliseconds 100
    }
    return $true
}

$asTask = [System.WindowsRuntimeSystemExtensions].GetMethods() | Where-Object {
    $_.Name -eq 'AsTask' -and $_.GetParameters().Count -eq 1 -and
    $_.GetParameters()[0].ParameterType.Name -eq 'IAsyncOperation`1'
}
function Wait-Async($Operation, [type] $Type) {
    $task = $asTask.MakeGenericMethod($Type).Invoke($null, @($Operation))
    $null = $task.Wait(5000)
    $task.Result
}

# Removes $Wanted from the history and tells whether it was there.
function Remove-FromHistory([string] $Wanted) {
    $result = Wait-Async ($history::GetHistoryItemsAsync()) ([Windows.ApplicationModel.DataTransfer.ClipboardHistoryItemsResult])
    foreach ($item in $result.Items) {
        if ($item.Content.Contains('Text') -and
            (Wait-Async ($item.Content.GetTextAsync()) ([string])) -ceq $Wanted) {
            return $history::DeleteItemFromHistory($item)
        }
    }
    return $false
}

function Read-Zero([string] $Format) {
    $data = $clipboard::GetData($Format)
    $data -is [IO.MemoryStream] -and $data.Length -ge 4 -and
        -not ($data.ToArray() | Where-Object { $_ -ne 0 })
}

$hasText = $clipboard::ContainsText()
if (-not $hasText -and $clipboard::GetDataObject().GetFormats($false).Count -gt 0) {
    'the clipboard holds something that could not be put back, copy any text first'
    exit 1
}
$before = if ($hasText) { $clipboard::GetText() }
$problems = @()
$process = $null
try {
    $hasHistory = $history::IsHistoryEnabled()
    if ($hasHistory) {
        # Proves that a text without protection does not go unnoticed.
        $clipboard::SetText("$Text/control")
        if (-not (Wait-Until { Remove-FromHistory "$Text/control" } 10)) {
            $problems += 'the history does not show what it should'
        }
    }
    $process = Start-Process (Join-Path $AppFolder $AppName) -PassThru -ArgumentList '--self-test=clipboard',
        '--data-dir', "`"$DataDir`""
    # Otherwise the exit code is missing later.
    $null = $process.Handle
    if (Wait-Until { $clipboard::GetText() -ceq $Text } 30) {
        foreach ($hint in $hints) {
            if (-not (Read-Zero $hint)) { $problems += "$hint is missing" }
        }
        if ($hasHistory) {
            Start-Sleep -Seconds 2
            if (Remove-FromHistory $Text) { $problems += 'the text is in the history' }
        }
    } else {
        $problems += 'the text is not there'
    }
} finally {
    if ($hasText) {
        # Nobody knows whether it was protected before, so now it is.
        $data = New-Object System.Windows.Forms.DataObject
        foreach ($hint in $hints) {
            $data.SetData($hint, (New-Object IO.MemoryStream (, [byte[]] (0, 0, 0, 0))))
        }
        $data.SetText($before)
        $clipboard::SetDataObject($data, $true)
    } else {
        $clipboard::Clear()
    }
    if ($process -and -not $process.WaitForExit(10000)) {
        $process.Kill()
        $process.WaitForExit()
    }
}
# The app waits for somebody else to copy something, and then it ends.
if ($process.ExitCode -ne 0) { $problems += "exit code $($process.ExitCode)" }
if ($problems) {
    $problems -join ', '
    exit 1
}
if ($hasHistory) { 'not in the history' } else { 'history is off' }
