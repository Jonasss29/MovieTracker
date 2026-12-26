# Runs the app in several redirect modes while Process Monitor records.
param([string[]] $Modes = @('none', 'temp', 'default'), [string] $Task = 'db')
$ErrorActionPreference = 'Stop'
$root = (Resolve-Path "$PSScriptRoot\..\..\.test-artifacts\phase-1").Path
$out = "$root\procmon"; $app = "$root\win"
if (Test-Path $out) { Remove-Item -Recurse -Force $out }
New-Item -ItemType Directory $out | Out-Null
Start-Process powershell.exe -Verb RunAs -WindowStyle Hidden -ArgumentList '-NoProfile', '-ExecutionPolicy', 'Bypass', '-File', "`"$PSScriptRoot\procmon_capture.ps1`"", '-OutDir', "`"$out`""
$limit = (Get-Date).AddSeconds(100)
while (-not (Test-Path "$out\ready")) {
    if (Test-Path "$out\done") { throw "capture failed: $(Get-Content "$out\capture-log.txt" -Raw)" }
    if ((Get-Date) -gt $limit) { throw 'Process Monitor did not start' }
    Start-Sleep -Milliseconds 300
}
foreach ($mode in $Modes) {
    if (Test-Path "$app\data") { Remove-Item -Recurse -Force "$app\data" }
    $p = Start-Process "$app\app-windows\movietracker_spike.exe" -ArgumentList "--task=$Task", "--redirect=$mode", '--hold=3' -PassThru
    if (-not $p.WaitForExit(30000)) { $p.Kill() }
    "$($p.Id) $mode" | Add-Content "$out\pids.txt"
    "$mode exit $($p.ExitCode); data/runtime: $((Get-ChildItem -Recurse "$app\data\runtime" -ErrorAction SilentlyContinue | ForEach-Object Name) -join ', ')"
}
New-Item -ItemType File "$out\stop" | Out-Null
$limit = (Get-Date).AddSeconds(120)
while (-not (Test-Path "$out\done") -and (Get-Date) -lt $limit) { Start-Sleep -Milliseconds 300 }
Get-Content "$out\capture-log.txt" | Select-Object -Last 6
Get-ChildItem $out | Select-Object Name, Length | Format-Table -AutoSize
