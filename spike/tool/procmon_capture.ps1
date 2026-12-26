# Runs elevated. Only starts and stops Process Monitor; the app itself is
# started by the caller without admin rights. The full capture contains other
# programs' activity, so only our own rows are kept and the rest is deleted.
param([Parameter(Mandatory)] [string] $OutDir, [string] $Marker = 'movietracker_sp')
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
        if ($line.IndexOf($Marker, [StringComparison]::OrdinalIgnoreCase) -ge 0) { $writer.WriteLine($line) }
    }
    $reader.Close(); $writer.Close()
    # Names and sizes only; the report folder is not readable without admin rights.
    Get-ChildItem "$env:ProgramData\Microsoft\Windows\WER" -Recurse -Force -ErrorAction SilentlyContinue |
        Where-Object { $_.FullName -match 'movietracker' -and -not $_.PSIsContainer } |
        ForEach-Object { '{0:HH:mm:ss} {1,9} {2}\{3}' -f $_.CreationTime, $_.Length, $_.Directory.Name, $_.Name } |
        Set-Content "$OutDir\wer.txt"
} finally {
    Remove-Item "$OutDir\capture*.pml", "$OutDir\capture-full*.csv" -ErrorAction SilentlyContinue
    New-Item -ItemType File -Force "$OutDir\done" | Out-Null
    Stop-Transcript | Out-Null
}
