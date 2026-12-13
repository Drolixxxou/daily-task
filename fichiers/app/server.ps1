# Daily Task : petit serveur local (aucun droit administrateur nécessaire) + fenêtre d'application
$ErrorActionPreference = 'Stop'
$here     = Split-Path -Parent $MyInvocation.MyCommand.Path
$dataDir  = Join-Path ([Environment]::GetFolderPath('MyDocuments')) 'Daily Task'
$dataFile = Join-Path $dataDir 'devoirs.json'
New-Item -ItemType Directory -Force -Path $dataDir | Out-Null
$utf8  = New-Object System.Text.UTF8Encoding($false)
$ascii = [System.Text.Encoding]::ASCII
$port  = 47615
$url   = "http://127.0.0.1:$port/"
$html  = Join-Path $here 'index.html'
$journal = Join-Path $here 'journal.txt'
function Write-Journal($msg) { try { Add-Content -LiteralPath $journal -Value ((Get-Date).ToString('yyyy-MM-dd HH:mm:ss') + '  ' + $msg) -Encoding UTF8 } catch { } }
trap {
    Write-Journal ('ERREUR : ' + $_)
    try { Add-Type -AssemblyName PresentationFramework; [System.Windows.MessageBox]::Show("Daily Task n'a pas pu démarrer.`n`n" + $_ + "`n`nDétails : " + $journal, 'Daily Task') | Out-Null } catch { }
    exit 1
}
if ((Test-Path $journal) -and (Get-Item -LiteralPath $journal).Length -gt 200000) { Remove-Item -LiteralPath $journal -Force }
Write-Journal 'Lancement'

function Find-Browser {
    $roots = @(${env:ProgramFiles(x86)}, $env:ProgramFiles, $env:LOCALAPPDATA) | Where-Object { $_ }
    foreach ($rel in @('Microsoft\Edge\Application\msedge.exe', 'Google\Chrome\Application\chrome.exe')) {
        foreach ($root in $roots) { $p = Join-Path $root $rel; if (Test-Path $p) { return $p } }
    }
    return $null
}
function Open-Window {
    $browser = Find-Browser
    $profil = Join-Path $env:LOCALAPPDATA 'DailyTask\profil'
    if ($browser) {
        Write-Journal ('Ouverture de la fenêtre avec ' + $browser)
        Start-Process -FilePath $browser -ArgumentList @("--app=$url", ('--user-data-dir="' + $profil + '"'), '--window-size=1120,840',
            '--no-first-run', '--no-default-browser-check', '--disable-features=msEdgeStartupBoost')
    } else { Start-Process $url }
}

# Écoute uniquement sur cet ordinateur (127.0.0.1) : pas besoin de droits administrateur
$listener = New-Object System.Net.Sockets.TcpListener([System.Net.IPAddress]::Loopback, $port)
try { $listener.Start() }
catch { Write-Journal 'Déjà en marche : on rouvre juste la fenêtre'; Open-Window; exit }
Write-Journal 'Serveur prêt'
Open-Window
. (Join-Path $here 'toast.ps1')

# Rappels : la veille démarre avec Windows et tourne sans fenêtre (voir veille.ps1)
function Start-Veille {
    try {
        $vbs = Join-Path $here 'veille.vbs'
        if (-not (Test-Path $vbs)) { return }
        $lien = Join-Path ([Environment]::GetFolderPath('Startup')) 'Daily Task rappels.lnk'
        if (-not (Test-Path $lien)) {
            $sc = (New-Object -ComObject WScript.Shell).CreateShortcut($lien)
            $sc.TargetPath = Join-Path $env:WINDIR 'System32\wscript.exe'; $sc.Arguments = '"' + $vbs + '"'; $sc.WorkingDirectory = $here
            $sc.IconLocation = (Join-Path $here 'daily-task.ico'); $sc.Description = 'Daily Task : rappels'; $sc.Save()
        }
        # une veille lancée avant une mise à jour tourne encore avec l'ancien code : on l'arrête pour relancer la nouvelle
        $ps1 = Get-Item (Join-Path $here 'veille.ps1')
        Get-CimInstance Win32_Process -Filter "Name='powershell.exe'" | Where-Object { $_.CommandLine -like '*\DailyTask\app\veille.ps1*' -or $_.CommandLine -like ('*' + $ps1.FullName + '*') } |
            Where-Object { $_.CreationDate -lt $ps1.LastWriteTime } | ForEach-Object { Stop-Process -Id $_.ProcessId -Force }
        Start-Sleep -Milliseconds 300
        Start-Process -FilePath (Join-Path $env:WINDIR 'System32\wscript.exe') -ArgumentList ('"' + $vbs + '"')
    } catch { Write-Journal ('Veille : ' + $_) }
}
Start-Veille

# Mise à jour sans réinstaller : télécharge les fichiers publiés sur le site, vérifie leur empreinte SHA-256, puis les remplace
$siteMaj = 'https://drolixxxou.github.io/daily-task/'
function Install-Maj {
    [Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12
    $wc = New-Object Net.WebClient
    $wc.Headers['Cache-Control'] = 'no-cache'
    $v = $utf8.GetString($wc.DownloadData($siteMaj + 'version.json?' + [DateTime]::Now.Ticks)) | ConvertFrom-Json
    $sha = [Security.Cryptography.SHA256]::Create()
    $recus = @{}
    foreach ($p in $v.fichiers.PSObject.Properties) {
        if ($p.Name -notmatch '^[\w.-]+$') { throw ('nom de fichier refusé : ' + $p.Name) }
        $b = $wc.DownloadData($siteMaj + 'app/' + $p.Name + '?' + [DateTime]::Now.Ticks)
        $h = -join ($sha.ComputeHash($b) | ForEach-Object { $_.ToString('x2') })
        if ($h -ne $p.Value) { throw ('empreinte incorrecte pour ' + $p.Name) }
        $recus[$p.Name] = $b
    }
    foreach ($n in $recus.Keys) { $tmp = Join-Path $here ($n + '.maj'); [IO.File]::WriteAllBytes($tmp, $recus[$n]); Move-Item -LiteralPath $tmp -Destination (Join-Path $here $n) -Force }
    Write-Journal ('Mise à jour installée : ' + $v.version)
    return $v.version
}

function Write-Reply($stream, $code, $text, $type) {
    $payload = $utf8.GetBytes($text)
    $reason = switch ($code) { 200 { 'OK' } 403 { 'Forbidden' } 404 { 'Not Found' } default { 'Error' } }
    $headText = "HTTP/1.1 $code $reason`r`nContent-Type: $type; charset=utf-8`r`nContent-Length: " + $payload.Length + "`r`nCache-Control: no-store`r`nConnection: close`r`n`r`n"
    $hb = $ascii.GetBytes($headText)
    $stream.Write($hb, 0, $hb.Length)
    $stream.Write($payload, 0, $payload.Length)
    $stream.Flush()
}
function Get-Stamp {
    if (Test-Path $dataFile) { return [int64]((Get-Item -LiteralPath $dataFile).LastWriteTimeUtc - [datetime]'1970-01-01').TotalMilliseconds }
    return 0
}
function Handle-Client($client) {
    # le navigateur ouvre parfois une connexion "en avance" sans rien envoyer : on ne l'attend pas longtemps
    $wait = 0
    while ($client.Available -eq 0 -and $wait -lt 1000) { Start-Sleep -Milliseconds 10; $wait += 10 }
    if ($client.Available -eq 0) { return }
    $client.ReceiveTimeout = 3000
    $stream = $client.GetStream()
    $buf = New-Object System.Collections.Generic.List[byte]
    while ($true) {
        $one = $stream.ReadByte()
        if ($one -lt 0) { return }
        $buf.Add([byte]$one)
        $n = $buf.Count
        if ($n -ge 4 -and $buf[$n - 4] -eq 13 -and $buf[$n - 3] -eq 10 -and $buf[$n - 2] -eq 13 -and $buf[$n - 1] -eq 10) { break }
        if ($n -gt 65536) { return }
    }
    $lines = $ascii.GetString($buf.ToArray()) -split "`r`n"
    $first = $lines[0] -split ' '
    if ($first.Count -lt 2) { return }
    $method = $first[0]
    $target = $first[1]
    $headers = @{}
    for ($i = 1; $i -lt $lines.Count; $i++) {
        $k = $lines[$i].IndexOf(':')
        if ($k -gt 0) { $headers[$lines[$i].Substring(0, $k).Trim().ToLower()] = $lines[$i].Substring($k + 1).Trim() }
    }
    $body = ''
    if ($headers['content-length']) {
        $len = [int]$headers['content-length']
        $bytes = New-Object byte[] $len
        $got = 0
        while ($got -lt $len) { $r = $stream.Read($bytes, $got, $len - $got); if ($r -le 0) { break }; $got += $r }
        $body = $utf8.GetString($bytes, 0, $got)
    }
    $origin = $headers['origin']
    if ($origin -and $origin -ne ('http://127.0.0.1:' + $port)) { Write-Reply $stream 403 'interdit' 'text/plain'; return }

    $q = $target.IndexOf('?')
    $route = if ($q -ge 0) { $target.Substring(0, $q) } else { $target }
    $since = $null
    if ($q -ge 0 -and $target.Substring($q + 1) -match 'since=(\d+)') { $since = [int64]$Matches[1] }

    if ($route -eq '/api/data' -and $method -eq 'GET') {
        $stamp = Get-Stamp
        if ($null -ne $since -and $since -eq $stamp) { Write-Reply $stream 200 '{"changed":false}' 'application/json'; return }
        $data = 'null'
        if (Test-Path $dataFile) { $data = [IO.File]::ReadAllText($dataFile, $utf8); if (-not $data.Trim()) { $data = 'null' } }
        Write-Reply $stream 200 ('{"changed":true,"mtime":' + $stamp + ',"data":' + $data + '}') 'application/json'
    }
    elseif ($route -eq '/api/data' -and $method -eq 'POST') {
        $null = $body | ConvertFrom-Json          # refuse ce qui n'est pas du JSON valide
        $tmp = $dataFile + '.tmp'
        [IO.File]::WriteAllText($tmp, $body, $utf8)
        Move-Item -LiteralPath $tmp -Destination $dataFile -Force
        Write-Reply $stream 200 ('{"mtime":' + (Get-Stamp) + '}') 'application/json'
    }
    elseif ($route -eq '/api/info') {
        Write-Reply $stream 200 (ConvertTo-Json @{ dataFile = $dataFile; plateforme = 'windows' } -Compress) 'application/json'
    }
    elseif ($route -eq '/api/maj' -and $method -eq 'POST') {
        try { $ver = Install-Maj; Write-Reply $stream 200 (ConvertTo-Json @{ ok = $true; version = $ver } -Compress) 'application/json' }
        catch { Write-Journal ('Mise à jour en échec : ' + $_); Write-Reply $stream 500 (ConvertTo-Json @{ ok = $false; erreur = [string]$_ } -Compress) 'application/json' }
    }
    elseif ($route -eq '/api/notifier' -and $method -eq 'POST') {
        $n = $body | ConvertFrom-Json
        $ok = Show-Toast ([string]$n.titre) ([string]$n.texte)
        Write-Reply $stream 200 (ConvertTo-Json @{ ok = $ok } -Compress) 'application/json'
    }
    elseif ($route -eq '/icone.png') {
        $b = [IO.File]::ReadAllBytes((Join-Path $here 'icone.png'))
        $hb = $ascii.GetBytes("HTTP/1.1 200 OK`r`nContent-Type: image/png`r`nContent-Length: " + $b.Length + "`r`nConnection: close`r`n`r`n")
        $stream.Write($hb, 0, $hb.Length); $stream.Write($b, 0, $b.Length); $stream.Flush()
    }
    elseif ($route -eq '/api/bye') {
        $script:byeAt = [DateTime]::Now
        Write-Reply $stream 200 '{}' 'application/json'
        return
    }
    elseif ($route -eq '/' -or $route -eq '/index.html') {
        Write-Reply $stream 200 ([IO.File]::ReadAllText($html, $utf8)) 'text/html'
    }
    else { Write-Reply $stream 404 'introuvable' 'text/plain' }
}

$script:byeAt = $null
$idle = [System.Diagnostics.Stopwatch]::StartNew()
while ($true) {
    if (-not $listener.Pending()) {
        if ($idle.Elapsed.TotalSeconds -gt 150) { Write-Journal 'Plus de nouvelles de la fenêtre : arrêt'; break }
        if ($script:byeAt -and ([DateTime]::Now - $script:byeAt).TotalSeconds -gt 3) { Write-Journal 'Fenêtre fermée : arrêt'; break }
        Start-Sleep -Milliseconds 25
        continue
    }
    $client = $listener.AcceptTcpClient()
    $idle.Restart()
    $script:byeAt = $null   # une nouvelle requête (ex. : la page se recharge) annule l'arrêt
    try { Handle-Client $client } catch { } finally { $client.Close() }
}
$listener.Stop()
