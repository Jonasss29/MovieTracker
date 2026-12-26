# Removes our own test leftovers: marker links in the clipboard history and the
# dump of the control crash. Never prints other clipboard entries.
$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.Runtime.WindowsRuntime
$null = [Windows.ApplicationModel.DataTransfer.Clipboard, Windows.ApplicationModel.DataTransfer, ContentType = WindowsRuntime]
$asTask = [System.WindowsRuntimeSystemExtensions].GetMethods() | Where-Object {
    $_.Name -eq 'AsTask' -and $_.GetParameters().Count -eq 1 -and
    $_.GetParameters()[0].ParameterType.Name -eq 'IAsyncOperation`1'
}
function Wait-Async($Operation, [type] $Type) {
    $task = $asTask.MakeGenericMethod($Type).Invoke($null, @($Operation)); $null = $task.Wait(5000); $task.Result
}
$current = Get-Clipboard -Raw -Format Text
$isOurs = $current -like 'https://example.org/spike-*'
$history = Wait-Async ([Windows.ApplicationModel.DataTransfer.Clipboard]::GetHistoryItemsAsync()) ([Windows.ApplicationModel.DataTransfer.ClipboardHistoryItemsResult])
$removed = 0; $restore = $null
foreach ($item in $history.Items) {
    $text = if ($item.Content.Contains('Text')) { Wait-Async $item.Content.GetTextAsync() ([string]) }
    if ($text -like 'https://example.org/spike-*' -or ($null -ne $text -and $text.Trim() -eq '')) {
        $null = [Windows.ApplicationModel.DataTransfer.Clipboard]::DeleteItemFromHistory($item); $removed++
    } elseif (-not $restore) { $restore = $item }
}
"clipboard held a test link: $isOurs, test links removed from history: $removed"
if (($isOurs -or [string]::IsNullOrWhiteSpace($current)) -and $restore) {
    "newest other entry put back: $([Windows.ApplicationModel.DataTransfer.Clipboard]::SetHistoryItemAsContent($restore))"
}
foreach ($dump in Get-ChildItem "$env:LOCALAPPDATA\CrashDumps" -Filter 'movietracker_spike.exe.*.dmp' -ErrorAction SilentlyContinue) {
    "dump $($dump.Name), $([math]::Round($dump.Length / 1MB, 1)) MB, removed"; Remove-Item $dump.FullName
}
