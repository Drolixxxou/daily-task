# Désinstalle Daily Task (tes devoirs dans Documents\Daily Task sont gardés)
foreach ($dir in @([Environment]::GetFolderPath('Desktop'), [Environment]::GetFolderPath('Programs'))) {
    Remove-Item -LiteralPath (Join-Path $dir 'Daily Task.lnk') -ErrorAction SilentlyContinue
}
Remove-Item -LiteralPath (Join-Path $env:LOCALAPPDATA 'DailyTask') -Recurse -Force -ErrorAction SilentlyContinue
Add-Type -AssemblyName PresentationFramework
[System.Windows.MessageBox]::Show("Daily Task a été désinstallé.`nTes devoirs sont toujours dans Documents\Daily Task.", 'Daily Task') | Out-Null
