# Records with Process Monitor for tools/bin/portability.dart, which starts this
# script with admin rights. Everything else, above all the app, runs without
# them. Both sides talk through files in $Folder: ready, stop, done and error.
param(
    [Parameter(Mandatory)] [string] $Procmon,
    [Parameter(Mandatory)] [string] $Folder,
    [Parameter(Mandatory)] [int] $Caller
)
$ErrorActionPreference = 'Stop'
$recording = Join-Path $Folder 'recording.pml'

function Wait-Until([scriptblock] $Condition, [int] $Seconds, [string] $Problem) {
    $limit = (Get-Date).AddSeconds($Seconds)
    while (-not (& $Condition)) {
        if ((Get-Date) -gt $limit) { throw $Problem }
        Start-Sleep -Milliseconds 200
    }
}

try {
    # Checked here, right before it gets admin rights.
    $signature = Get-AuthenticodeSignature -LiteralPath $Procmon
    if ($signature.Status -ne 'Valid' -or
        $signature.SignerCertificate.Subject -notmatch '(^|, )O=Microsoft Corporation(,|$)') {
        throw 'Process Monitor is not signed by Microsoft'
    }
    if (Get-Process Procmon, Procmon64 -ErrorAction SilentlyContinue) {
        throw 'Process Monitor is already running, close it first'
    }

    $recorder = Start-Process $Procmon -PassThru -ArgumentList '/AcceptEula', '/Quiet',
        '/Minimized', '/NoFilter', '/BackingFile', "`"$recording`""
    Start-Process $Procmon -ArgumentList '/WaitForIdle' -Wait
    # The first events take a moment to arrive in the file.
    Wait-Until { (Test-Path $recording) -and (Get-Item $recording).Length -gt 1MB } 60 `
        'Process Monitor records nothing'
    New-Item -ItemType File "$Folder\ready" | Out-Null

    # Also ends if the caller was closed.
    while (-not (Test-Path "$Folder\stop") -and
        (Get-Process -Id $Caller -ErrorAction SilentlyContinue)) {
        Start-Sleep -Milliseconds 200
    }
    # Events from the network arrive about a second late.
    Start-Sleep -Seconds 3
    Start-Process $Procmon -ArgumentList '/Terminate' -Wait
    if (-not $recorder.WaitForExit(60000)) { throw 'Process Monitor does not stop' }
    if (Test-Path "$Folder\stop") {
        Start-Process $Procmon -Wait -ArgumentList '/Quiet', '/NoFilter',
            '/OpenLog', "`"$recording`"", '/SaveAs', "`"$Folder\recording.csv`""
    }
} catch {
    "$_" | Out-File -Encoding utf8 "$Folder\error"
} finally {
    if ($recorder -and -not $recorder.HasExited) {
        Start-Process $Procmon -ArgumentList '/Terminate' -Wait
    }
    # It shows what every other program did in the meantime.
    Remove-Item "$Folder\recording*.pml" -ErrorAction SilentlyContinue
    New-Item -ItemType File "$Folder\done" | Out-Null
}
