# Runs elevated. Only starts and stops Process Monitor; the app itself is
# started by the caller without admin rights. The full capture contains other
# programs' activity, so only our own rows are kept and the rest is deleted.
param([Parameter(Mandatory)] [string] $OutDir, [string] $ProcessName = 'movietracker_spike.exe')
$ErrorActionPreference = 'Stop'
Start-Transcript -Path "$OutDir\capture-log.txt" -Force | Out-Null
try {
    $link = (Get-Command procmon.exe, Procmon64.exe -ErrorAction SilentlyContinue | Select-Object -First 1).Source
    $target = (Get-Item $link).Target
    $procmon = if ($target) { @($target)[0] } else { $link }
    $pml = "$OutDir\capture.pml"; $csv = "$OutDir\capture-full.csv"
    & $procmon /AcceptEula /Quiet /Minimized /BackingFile $pml
    & $procmon /WaitForIdle | Out-Null
    # The driver needs a moment before events really arrive in the file.
    while (-not (Test-Path $pml) -or (Get-Item $pml).Length -lt 1MB) { Start-Sleep -Milliseconds 300 }
    Start-Sleep -Seconds 3
    New-Item -ItemType File -Force "$OutDir\ready" | Out-Null
    $deadline = (Get-Date).AddSeconds(120)
    while (-not (Test-Path "$OutDir\stop") -and (Get-Date) -lt $deadline) { Start-Sleep -Milliseconds 300 }
    Start-Process $procmon -ArgumentList '/Terminate' -Wait
    Start-Process $procmon -ArgumentList '/OpenLog', $pml, '/SaveAs', $csv, '/Quiet' -Wait
    $reader = [IO.File]::OpenText($csv); $writer = [IO.File]::CreateText("$OutDir\own.csv")
    $writer.WriteLine($reader.ReadLine())
    while ($null -ne ($line = $reader.ReadLine())) {
        if ($line.IndexOf($ProcessName, [StringComparison]::OrdinalIgnoreCase) -ge 0) { $writer.WriteLine($line) }
    }
    $reader.Close(); $writer.Close()
} finally {
    Remove-Item "$OutDir\capture*.pml", "$OutDir\capture-full*.csv" -ErrorAction SilentlyContinue
    New-Item -ItemType File -Force "$OutDir\done" | Out-Null
    Stop-Transcript | Out-Null
}
