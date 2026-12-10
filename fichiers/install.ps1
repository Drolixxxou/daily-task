$ErrorActionPreference = 'Stop'
try {
    $src  = Join-Path (Split-Path -Parent $MyInvocation.MyCommand.Path) 'app'
    $dest = Join-Path $env:LOCALAPPDATA 'DailyTask\app'
    New-Item -ItemType Directory -Force -Path $dest | Out-Null
    Get-ChildItem -Path $src | ForEach-Object { Copy-Item -Path $_.FullName -Destination $dest -Recurse -Force }
    Get-ChildItem -Path $dest -Recurse -File | Unblock-File -ErrorAction SilentlyContinue
    New-Item -ItemType Directory -Force -Path (Join-Path ([Environment]::GetFolderPath('MyDocuments')) 'Daily Task') | Out-Null

    $ws = New-Object -ComObject WScript.Shell
    foreach ($dir in @([Environment]::GetFolderPath('Desktop'), [Environment]::GetFolderPath('Programs'))) {
        $lnk = $ws.CreateShortcut((Join-Path $dir 'Daily Task.lnk'))
        $lnk.TargetPath = Join-Path $env:WINDIR 'System32\wscript.exe'
        $lnk.Arguments = '"' + (Join-Path $dest 'lancer.vbs') + '"'
        $lnk.WorkingDirectory = $dest
        $lnk.IconLocation = (Join-Path $dest 'daily-task.ico') + ',0'
        $lnk.Description = 'Daily Task : tes devoirs'
        $lnk.Save()
    }
    Add-Type -AssemblyName PresentationFramework
    [System.Windows.MessageBox]::Show("Daily Task est installé !`n`nTu as une icône « Daily Task » sur ton bureau et dans le menu Démarrer.`nTes devoirs sont enregistrés dans Documents\Daily Task.", 'Daily Task') | Out-Null
    Start-Process -FilePath (Join-Path $env:WINDIR 'System32\wscript.exe') -ArgumentList ('"' + (Join-Path $dest 'lancer.vbs') + '"')
} catch {
    Write-Host ''
    Write-Host 'ERREUR pendant l''installation :' -ForegroundColor Red
    Write-Host $_
    Read-Host 'Appuie sur Entrée pour fermer'
}
