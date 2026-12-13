# Daily Task : rappels en arrière-plan. Démarre avec Windows (sans fenêtre) et envoie les notifications
# même quand l'appli est fermée. Un rappel dont l'heure est passée (PC éteint) arrive dès que possible, marqué « manqué ».
$ErrorActionPreference = 'SilentlyContinue'
$mutex = New-Object System.Threading.Mutex($false, 'Local\DailyTaskVeille')
if (-not $mutex.WaitOne(0)) { exit }
$here = Split-Path -Parent $MyInvocation.MyCommand.Path
. (Join-Path $here 'toast.ps1')
$utf8 = New-Object System.Text.UTF8Encoding($false)
$dataFile = Join-Path ([Environment]::GetFolderPath('MyDocuments')) 'Daily Task\devoirs.json'
$etatFile = Join-Path $env:LOCALAPPDATA 'DailyTask\rappels-envoyes.txt'
$lien = Join-Path ([Environment]::GetFolderPath('Startup')) 'Daily Task rappels.lnk'
$envoyes = @{}
if (Test-Path $etatFile) { foreach ($l in [IO.File]::ReadAllLines($etatFile)) { if ($l) { $envoyes[$l] = 1 } } }
$fr = [Globalization.CultureInfo]::GetCultureInfo('fr-FR')
$moi = Join-Path $here 'veille.ps1'; $version = (Get-Item $moi).LastWriteTime

function Save-Etat($jour) {
    $garde = @($envoyes.Keys | Where-Object { $_ -like "*|$jour|*" -or $_ -like "*|$jour" })
    $envoyes.Clear(); foreach ($k in $garde) { $envoyes[$k] = 1 }
    [IO.File]::WriteAllLines($etatFile, [string[]]$garde)
}
function Get-Pour($pour, $now) {
    if (-not $pour) { return '' }
    try { $d = [datetime]::ParseExact($pour, 'yyyy-MM-dd', $null) } catch { return '' }
    $n = ($d.Date - $now.Date).Days
    if ($n -lt 0) { return 'En retard !' } elseif ($n -eq 0) { return "À rendre aujourd'hui" } elseif ($n -eq 1) { return 'À rendre demain' }
    return 'À rendre ' + $d.ToString('dddd d MMMM', $fr)
}

while ($true) {
    if (-not (Test-Path (Join-Path $here 'index.html'))) { Remove-Item -LiteralPath $lien -Force; exit }   # appli désinstallée
    if ((Get-Item $moi).LastWriteTime -ne $version) {   # mise à jour : on relance la nouvelle version
        $mutex.ReleaseMutex(); Start-Process -FilePath (Join-Path $env:WINDIR 'System32\wscript.exe') -ArgumentList ('"' + (Join-Path $here 'veille.vbs') + '"'); exit
    }
    $now = Get-Date; $jour = $now.ToString('yyyy-MM-dd'); $demain = $now.AddDays(1).ToString('yyyy-MM-dd')
    $d = $null
    try { $d = [IO.File]::ReadAllText($dataFile, $utf8) | ConvertFrom-Json } catch { }
    if ($d -and $d.devoirs -and ($null -eq $d.settings.veille -or $d.settings.veille)) {
        $change = $false
        foreach ($dv in @($d.devoirs)) {
            $r = $dv.rappel
            if ($dv.fait -or -not $r -or -not $r.heures) { continue }
            if ($r.mode -eq 'jours') { $actif = @($r.jours) -contains $jour }
            else { $actif = (-not $r.debut -or $jour -ge $r.debut) -and (-not $dv.pour -or $jour -le $dv.pour) }
            if (-not $actif) { continue }
            # heure où le rappel a été enregistré : une heure déjà passée à ce moment-là n'est pas un rappel « manqué »
            $cree = $null
            if ($r.cree) { try { $cree = [DateTimeOffset]::FromUnixTimeMilliseconds([int64]$r.cree).LocalDateTime } catch { } }
            foreach ($h in @($r.heures)) {
                try { $at = [datetime]::ParseExact("$jour $h", 'yyyy-MM-dd HH:mm', $null) } catch { continue }
                $cle = "$($dv.id)|$jour|$h"
                if ($at -gt $now -or $envoyes[$cle]) { continue }
                if ($cree -and $at -lt $cree) { $envoyes[$cle] = 1; $change = $true; continue }
                $titre = if ($dv.titre) { $dv.titre } else { 'Devoir' }
                $reste = @($dv.sous | Where-Object { -not $_.fait }).Count
                $texte = (Get-Pour $dv.pour $now)
                if ($reste -gt 0) { $texte = ($texte + ' · ' + $reste + ' sous-tâche' + $(if ($reste -gt 1) { 's' } else { '' }) + ' à faire').Trim(' ·') }
                if (($now - $at).TotalMinutes -gt 3) { $texte = "Rappel manqué (prévu à $h). " + $texte }
                if (-not $texte) { $texte = "C'est l'heure !" }
                Show-Toast ('🔔 ' + $titre) $texte | Out-Null
                $envoyes[$cle] = 1; $change = $true
            }
        }
        # récap du soir : ce qu'il reste pour demain
        $rc = $d.settings.recap
        if ($rc) {
            try { $at = [datetime]::ParseExact("$jour $rc", 'yyyy-MM-dd HH:mm', $null) } catch { $at = $null }
            $cle = "recap|$jour"
            if ($at -and $at -le $now -and -not $envoyes[$cle] -and ($now - $at).TotalHours -lt 3) {
                $l = @($d.devoirs | Where-Object { -not $_.fait -and $_.pour -eq $demain })
                $e = @($d.devoirs | ForEach-Object { $p = $_; @($_.sous | Where-Object { -not $_.fait -and $_.jour -eq $demain } | ForEach-Object { $p.titre + ' : ' + $_.titre }) })
                $n = $l.Count + $e.Count
                if ($n -gt 0) {
                    $noms = (@($l | ForEach-Object { $_.titre }) + $e | Select-Object -First 4) -join ', '
                    Show-Toast ("🌙 Pour demain : " + $n + ' chose' + $(if ($n -gt 1) { 's' } else { '' })) $noms | Out-Null
                }
                $envoyes[$cle] = 1; $change = $true
            }
        }
        if ($change) { Save-Etat $jour }
    }
    Start-Sleep -Seconds 20
}
