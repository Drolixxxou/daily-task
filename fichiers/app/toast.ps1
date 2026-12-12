# Daily Task : notification Windows native (centre de notifications), au nom de « Daily Task »
function Show-Toast([string]$titre, [string]$texte) {
    try {
        $id = 'DailyTask.Rappels'
        $cle = "HKCU:\Software\Classes\AppUserModelId\$id"
        if (-not (Test-Path $cle)) {
            New-Item -Path $cle -Force | Out-Null
            New-ItemProperty -Path $cle -Name DisplayName -Value 'Daily Task' -PropertyType String -Force | Out-Null
            $ico = Join-Path (Split-Path -Parent $PSCommandPath) 'icone.png'
            if (Test-Path $ico) { New-ItemProperty -Path $cle -Name IconUri -Value $ico -PropertyType String -Force | Out-Null }
        }
        [Windows.UI.Notifications.ToastNotificationManager, Windows.UI.Notifications, ContentType = WindowsRuntime] | Out-Null
        [Windows.Data.Xml.Dom.XmlDocument, Windows.Data.Xml.Dom.XmlDocument, ContentType = WindowsRuntime] | Out-Null
        $e = { param($s) [Security.SecurityElement]::Escape([string]$s) }
        $xml = New-Object Windows.Data.Xml.Dom.XmlDocument
        $xml.LoadXml("<toast scenario='reminder'><visual><binding template='ToastGeneric'><text>" + (& $e $titre) + "</text><text>" + (& $e $texte) + "</text></binding></visual><actions><action content='OK' arguments='ok' activationType='system'/></actions><audio src='ms-winsoundevent:Notification.Reminder'/></toast>")
        [Windows.UI.Notifications.ToastNotificationManager]::CreateToastNotifier($id).Show([Windows.UI.Notifications.ToastNotification]::new($xml))
        return $true
    } catch { return $false }
}
