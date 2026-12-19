# Nexile: oyunun Client.txt kaydini ve oyunda Ctrl+C ile kopyalanan esyayi okur.
# Oyuna tus gondermez, oyun dosyasini degistirmez. Internete yalnizca sen build linki yukleyince baglanir. Sayfa esya resimlerini web.poecdn.com adresinden alir.
param([string]$Log, [string]$ClipTest, [string]$Veri, [switch]$App, [switch]$Sessiz)
$ErrorActionPreference = 'Stop'
$port = 48213
$url = "http://localhost:$port/"
$utf8 = New-Object System.Text.UTF8Encoding($false)
$no = try { [int]([IO.File]::ReadAllText((Join-Path $PSScriptRoot 'surum.json'), $utf8) | ConvertFrom-Json).surum } catch { 0 }
$surum = "nexile-$no"
# Build, esya ve isaretler burada durur: tarayici degisse de kaybolmaz. Bilgisayardan cikmaz.
if (-not $Veri -and $env:LOCALAPPDATA -and -not $ClipTest) { $Veri = Join-Path $env:LOCALAPPDATA 'Nexile\veri' }
$kayit = if ($Veri) { Join-Path $Veri 'kayit.json' } else { '' }

# Uygulama kipinde siyah pencere yok, mesajlar kutuda cikar.
# Windows dili Turkce degilse mesajlar Ingilizce
function Dil([string]$t, [string]$e) { if ([Globalization.CultureInfo]::CurrentUICulture.Name -like 'tr*') { $t } else { $e } }
function Say([string]$m) {
  if ($App -and -not $ClipTest) { Add-Type -AssemblyName System.Windows.Forms; [void][System.Windows.Forms.MessageBox]::Show($m, 'Nexile') } else { Write-Host $m }
}
function Find-Browser {
  $yol = [ordered]@{ 'msedge.exe' = 'Microsoft\Edge\Application'; 'chrome.exe' = 'Google\Chrome\Application'; 'brave.exe' = 'BraveSoftware\Brave-Browser\Application'; 'vivaldi.exe' = 'Vivaldi\Application' }
  foreach ($ad in $yol.Keys) {
    foreach ($r in ${env:ProgramFiles(x86)}, $env:ProgramFiles, $env:ProgramW6432, $env:LOCALAPPDATA) {
      if ($r) { $f = Join-Path (Join-Path $r $yol[$ad]) $ad; if (Test-Path -LiteralPath $f) { return $f } }
    }
    foreach ($k in 'HKCU:', 'HKLM:') {
      foreach ($alt in 'SOFTWARE', 'SOFTWARE\WOW6432Node') {
        $f = try { (Get-ItemProperty -LiteralPath "$k\$alt\Microsoft\Windows\CurrentVersion\App Paths\$ad" -ErrorAction Stop).'(default)' } catch { '' }
        if ($f) { $f = $f.Trim([char]34); if (Test-Path -LiteralPath $f) { return $f } }
      }
    }
  }
}
function Open-Page {
  if ($ClipTest -or $Sessiz) { return }
  $exe = Find-Browser
  if ($exe) { try { Start-Process -FilePath $exe -ArgumentList "--app=$url", '--window-size=1140,900'; return } catch { } }
  Start-Process $url
}

Add-Type -TypeDefinition @'
using System; using System.Runtime.InteropServices;
public static class MonkClip {
  [DllImport("user32.dll")] static extern uint GetClipboardSequenceNumber();
  [DllImport("user32.dll", SetLastError = true)] static extern bool OpenClipboard(IntPtr h);
  [DllImport("user32.dll")] static extern bool CloseClipboard();
  [DllImport("user32.dll")] static extern IntPtr GetClipboardData(uint f);
  [DllImport("user32.dll")] static extern bool IsClipboardFormatAvailable(uint f);
  [DllImport("kernel32.dll")] static extern IntPtr GlobalLock(IntPtr h);
  [DllImport("kernel32.dll")] static extern bool GlobalUnlock(IntPtr h);
  public static long Seq() { return GetClipboardSequenceNumber(); }
  // null: pano mesgul, tekrar dene. Bos: metin yok.
  public static string Read() {
    for (int i = 0; i < 10; i++) {
      if (OpenClipboard(IntPtr.Zero)) {
        try {
          if (!IsClipboardFormatAvailable(13)) return "";
          IntPtr h = GetClipboardData(13); if (h == IntPtr.Zero) return null;
          IntPtr p = GlobalLock(h); if (p == IntPtr.Zero) return null;
          try { return Marshal.PtrToStringUni(p); } finally { GlobalUnlock(h); }
        } finally { CloseClipboard(); }
      }
      System.Threading.Thread.Sleep(15);
    }
    return null;
  }
}
'@

function Find-Log {
  $tail = 'steamapps\common\Path of Exile 2\logs\Client.txt'
  $saved = Join-Path $env:LOCALAPPDATA 'MonkServisi\log.txt'
  $list = @()
  if (Test-Path -LiteralPath $saved) { $list += (Get-Content -LiteralPath $saved -TotalCount 1) }
  $steam = (Get-ItemProperty 'HKCU:\Software\Valve\Steam' -ErrorAction SilentlyContinue).SteamPath
  if ($steam) {
    $list += "$steam\$tail"
    $vdf = "$steam\steamapps\libraryfolders.vdf"
    if (Test-Path -LiteralPath $vdf) {
      foreach ($m in [regex]::Matches([IO.File]::ReadAllText($vdf), '"path"\s+"([^"]+)"')) { $list += ($m.Groups[1].Value -replace '\\\\', '\') + "\$tail" }
    }
  }
  foreach ($d in [IO.DriveInfo]::GetDrives()) {
    if ($d.DriveType -ne 'Fixed') { continue }
    $r = $d.RootDirectory.FullName
    foreach ($p in "Program Files (x86)\Grinding Gear Games\Path of Exile 2\logs\Client.txt", "Grinding Gear Games\Path of Exile 2\logs\Client.txt", "Path of Exile 2\logs\Client.txt", "Program Files (x86)\Steam\$tail", "SteamLibrary\$tail", "Steam\$tail", "Games\Path of Exile 2\logs\Client.txt", "Program Files\Epic Games\PathOfExile2\logs\Client.txt") { $list += $r + $p }
  }
  foreach ($p in $list) { if ($p -and (Test-Path -LiteralPath $p)) { return $p } }
  Write-Host (Dil 'Client.txt bulunamadi. Acilan pencereden oyun klasorundeki logs\Client.txt dosyasini sec.' 'Client.txt was not found. Pick logs\Client.txt from your game folder in the window that opens.')
  Add-Type -AssemblyName System.Windows.Forms
  $f = New-Object System.Windows.Forms.OpenFileDialog
  $f.Title = Dil 'Path of Exile 2\logs\Client.txt dosyasini sec' 'Pick Path of Exile 2\logs\Client.txt'
  $f.Filter = 'Client.txt|Client.txt'
  if ($f.ShowDialog() -ne 'OK') { return $null }
  New-Item -ItemType Directory -Force -Path (Split-Path $saved) | Out-Null
  Set-Content -LiteralPath $saved -Value $f.FileName -Encoding UTF8
  return $f.FileName
}

if (-not $Log) { $Log = Find-Log }
if (-not $Log) { Say (Dil 'Client.txt secilmedi, uygulama kapaniyor.' 'No Client.txt was picked, the app will close.'); exit 1 }

# Sohbet satirlari disarida kalir: yalnizca oyunun kendi yazdigi satirlar eslesir.
$rx = New-Object regex('^(\S+ \S+) .*?\[(?:INFO|DEBUG) Client \d+\] ((?:: \S+ \([^)]+\) is now level \d+|: \S+ \([^)]+\) artık \d+\. seviyede|: \S+ has received .+|: You have received \d+ .+|\[SCENE\] Set Source \[[^(\]][^\]]*\]|Successfully (?:un)?allocated passive skill id: .+|Async connecting to \S+\.login\.\S+|Generating level \d+ area "[^"]+").*)$', 'Compiled')
$lines = New-Object 'System.Collections.Generic.List[string]'
$clips = New-Object 'System.Collections.Generic.List[string]'
$script:pos = [long]0
$script:rest = New-Object byte[] 0
$script:online = $false
$script:err = ''
$session = [guid]::NewGuid().ToString('N')

function Read-Log {
  $fs = New-Object IO.FileStream($Log, [IO.FileMode]::Open, [IO.FileAccess]::Read, ([IO.FileShare]::ReadWrite -bor [IO.FileShare]::Delete))
  try {
    if ($fs.Length -lt $script:pos) { $script:pos = [long]0; $script:rest = New-Object byte[] 0 }
    if ($fs.Length -eq $script:pos) { return }
    [void]$fs.Seek($script:pos, 'Begin')
    $buf = New-Object byte[] 4194304
    while (($n = $fs.Read($buf, 0, $buf.Length)) -gt 0) {
      $script:pos += $n
      $all = New-Object byte[] ($script:rest.Length + $n)
      [Buffer]::BlockCopy($script:rest, 0, $all, 0, $script:rest.Length)
      [Buffer]::BlockCopy($buf, 0, $all, $script:rest.Length, $n)
      $cut = [Array]::LastIndexOf($all, [byte]10)
      if ($cut -lt 0) { $script:rest = $all; continue }
      foreach ($l in $utf8.GetString($all, 0, $cut + 1).Split("`n")) {
        if ($l.IndexOf(' Client ') -lt 0) { continue }
        $m = $rx.Match($l.TrimEnd("`r"))
        if ($m.Success) { $lines.Add($m.Groups[2].Value) }
      }
      $script:rest = New-Object byte[] ($all.Length - $cut - 1)
      [Buffer]::BlockCopy($all, $cut + 1, $script:rest, 0, $script:rest.Length)
    }
  } finally { $fs.Dispose() }
}

function Clip-Seq { if ($ClipTest) { if (Test-Path $ClipTest) { (Get-Item $ClipTest).LastWriteTimeUtc.Ticks } else { 0 } } else { [MonkClip]::Seq() } }
$script:clip = ''
# Pano yalnizca yeni bir kopyalama olunca okunur. Esya metni degilse hicbir yerde saklanmaz.
function Read-Clip {
  $s = Clip-Seq
  if ($s -eq $script:seq) { return }
  $now = (Get-Date).ToString('HH:mm:ss')
  if ($ClipTest) { $t = [IO.File]::ReadAllText($ClipTest) } else { $t = [MonkClip]::Read() }
  if ($null -eq $t) { $script:clip = "$now pano meşgul, yeniden deneniyor."; return }
  $script:seq = $s
  if ($t.Length -lt 8000 -and $t -match '^\s*(Item Class|Rarity|Eşya Sınıfı|Nadirlik): ') { $clips.Add($t.Trim()); $script:clip = "$now kopyalama okundu." }
  else { $script:clip = "$now bir kopyalama görüldü ama eşya metni değil." }
}

# Build linkini, sitenin ham PoB kodu veren adresine cevirir. Baska hicbir siteye baglanmaz.
function Get-BuildUrl([string]$u) {
  $p = ($u -replace '^https?://', '') -replace '^www\.', ''
  $map = @(
    @('^pobb\.in/(?:pob/)?([\w-]+)', 'https://pobb.in/pob/{0}'),
    @('^maxroll\.gg/poe2/pob/([\w-]+)', 'https://maxroll.gg/poe2/api/pob/{0}'),
    @('^poe2?\.ninja/(?:poe2/)?pob/(?:raw/)?([\w-]+)', 'https://poe.ninja/poe2/pob/raw/{0}'),
    @('^pob\.codes/b/([\w-]+)', 'https://api.pob.codes/{0}/raw'),
    @('^poe2db\.tw/(?:\w\w/)?pob/([\w-]+)', 'https://poe2db.tw/pob/{0}/raw'),
    @('^pastebin\.com/(?:raw/)?(\w+)', 'https://pastebin.com/raw/{0}')
  )
  foreach ($m in $map) { if ($p -match $m[0]) { return ($m[1] -f $Matches[1]) } }
  return $null
}
function Get-BuildText([string]$u) {
  [Net.ServicePointManager]::SecurityProtocol = [Net.ServicePointManager]::SecurityProtocol -bor [Net.SecurityProtocolType]::Tls12
  $r = Invoke-WebRequest -Uri $u -UseBasicParsing -TimeoutSec 20 -UserAgent 'Nexile/1.0'
  if ($r.Content -is [byte[]]) { return $utf8.GetString($r.Content) }
  return [string]$r.Content
}

# ---- Guncelleme: yalnizca guncelle.txt icindeki adresten, yalnizca asagidaki dosyalar, sha256 tutarsa kurulur.
# Kendiliginden kurulmaz, sayfadaki Guncelle dugmesine basilir.
$parca = 'servis.ps1', 'sayfa.html', 'agac.json', 'gemler.json', 'resim.json', 'turkce.json', 'pazar.json', 'simge.ico'
$script:bakis = [DateTime]::MinValue; $script:yeni = $null
function Get-Adres {
  $f = Join-Path $PSScriptRoot 'guncelle.txt'
  if (-not (Test-Path -LiteralPath $f)) { return '' }
  $a = ([IO.File]::ReadAllText($f, $utf8)).Trim()
  if ($a -match '^https://raw\.githubusercontent\.com/[\w.-]+/[\w.-]+/[\w./-]+/$' -or ($ClipTest -and $a -match '^http://localhost:\d+/$')) { return $a }
  return ''
}
function Get-Uzak([string]$ad) {
  [Net.ServicePointManager]::SecurityProtocol = [Net.ServicePointManager]::SecurityProtocol -bor [Net.SecurityProtocolType]::Tls12
  $w = New-Object Net.WebClient; $w.Headers.Add('User-Agent', 'Nexile'); $w.Headers.Add('Cache-Control', 'no-cache')
  try { return , $w.DownloadData((Get-Adres) + $ad) } finally { $w.Dispose() }
}
function Find-Yeni([bool]$zorla) {
  if (-not (Get-Adres)) { return $null }
  if ($zorla -or ([DateTime]::UtcNow - $script:bakis).TotalMinutes -gt 30) {
    $script:bakis = [DateTime]::UtcNow
    try { $script:yeni = $utf8.GetString((Get-Uzak "surum.json?t=$([DateTime]::UtcNow.Ticks)")) | ConvertFrom-Json } catch { }
  }
  if ($script:yeni -and [int]$script:yeni.surum -gt $no) { return $script:yeni }
  return $null
}
function Install-Yeni {
  $y = Find-Yeni $true
  if (-not $y) { throw 'yeni surum bulunamadi' }
  $tmp = Join-Path ([IO.Path]::GetTempPath()) ('nexile-' + [guid]::NewGuid().ToString('N'))
  [void][IO.Directory]::CreateDirectory($tmp)
  $sha = [Security.Cryptography.SHA256]::Create()
  try {
    $adlar = @($y.dosyalar.PSObject.Properties | ForEach-Object { $_.Name })
    foreach ($a in $adlar) { if ($parca -cnotcontains $a) { throw "beklenmeyen dosya: $a" } }
    foreach ($a in $parca) { if ($adlar -cnotcontains $a) { throw "eksik dosya: $a" } }
    foreach ($a in $adlar) {
      $b = Get-Uzak "$($a)?s=$([int]$y.surum)"
      $h = ([BitConverter]::ToString($sha.ComputeHash($b)) -replace '-', '').ToLowerInvariant()
      if ($h -cne [string]$y.dosyalar.$a) { throw "dosya dogrulanamadi: $a" }
      [IO.File]::WriteAllBytes((Join-Path $tmp $a), $b)
    }
    # hepsi dogrulandiktan sonra yerine konur, eskiler yedeklenir
    $yd = Join-Path $PSScriptRoot 'onceki'; [void][IO.Directory]::CreateDirectory($yd)
    foreach ($a in $adlar) { $e = Join-Path $PSScriptRoot $a; if (Test-Path -LiteralPath $e) { [IO.File]::Copy($e, (Join-Path $yd $a), $true) } }
    try { foreach ($a in $adlar) { [IO.File]::Copy((Join-Path $tmp $a), (Join-Path $PSScriptRoot $a), $true) } }
    catch { foreach ($a in $adlar) { $e = Join-Path $yd $a; if (Test-Path -LiteralPath $e) { [IO.File]::Copy($e, (Join-Path $PSScriptRoot $a), $true) } }; throw }
    [IO.File]::WriteAllText((Join-Path $PSScriptRoot 'surum.json'), (ConvertTo-Json -InputObject @{ surum = [int]$y.surum } -Compress), $utf8)
  } finally { $sha.Dispose(); [IO.Directory]::Delete($tmp, $true) }
}
function Restart-Servis {
  $t = { param($x) '"' + $x + '"' }
  $a = @('-NoProfile'); if ($env:OS -eq 'Windows_NT') { $a += '-STA'; if ($App) { $a += '-WindowStyle', 'Hidden' }; $a += '-ExecutionPolicy', 'Bypass' }
  $a += '-File', (& $t (Join-Path $PSScriptRoot 'servis.ps1')), '-Sessiz', '-Log', (& $t $Log)
  if ($App) { $a += '-App' }; if ($Veri) { $a += '-Veri', (& $t $Veri) }; if ($ClipTest) { $a += '-ClipTest', (& $t $ClipTest) }
  $s = @{ FilePath = (Get-Process -Id $PID).Path; ArgumentList = $a }
  if ($env:OS -eq 'Windows_NT' -and $App) { $s.WindowStyle = 'Hidden' }
  Start-Process @s
}

$srv = New-Object System.Net.HttpListener
$srv.Prefixes.Add($url)
try { $srv.Start() } catch {
  $eski = try { (Invoke-WebRequest -Uri ($url + 'surum') -UseBasicParsing -TimeoutSec 4).Content } catch { '' }
  if ($eski -ne $surum) { Say (Dil 'Servisin eski bir surumu acik. Once onun siyah penceresini kapat, sonra yeniden ac.' 'An older version is still running. Close its black window first, then open Nexile again.'); exit }
  Open-Page
  exit
}
Write-Host "Log: $Log"
Write-Host "Nexile: $url"
Write-Host (Dil 'Sayfadaki Online dugmesine basana kadar hicbir sey okunmaz. Kapatmak icin bu pencereyi kapat.' 'Nothing is read until you press Go online on the page. Close this window to quit.')
Open-Page

function Send($ctx, [string]$body, [string]$type, [int]$code = 200) {
  $b = $utf8.GetBytes($body)
  $ctx.Response.StatusCode = $code
  $ctx.Response.ContentType = $type
  $ctx.Response.Headers.Add('Cache-Control', 'no-store')
  $ctx.Response.ContentLength64 = $b.Length
  $ctx.Response.OutputStream.Write($b, 0, $b.Length)
  $ctx.Response.Close()
}

$son = [DateTime]::UtcNow; $tur = $son; $bitis = [DateTime]::MaxValue
$wait = $srv.GetContextAsync()
$next = [DateTime]::UtcNow
while ($true) {
  if ($App) {
    # Pencere kapaninca servis de kapanir. Bilgisayar uykudan donduyse sure bastan sayilir.
    $simdi = [DateTime]::UtcNow
    if (($simdi - $tur).TotalSeconds -gt 30) { $son = $simdi }
    $tur = $simdi
    if ($simdi -gt $bitis -or ($simdi - $son).TotalMinutes -gt 5) { $srv.Stop(); exit }
  }
  if ($wait.Wait(150)) {
    $c = $wait.Result
    $wait = $srv.GetContextAsync()
    try {
      $q = $c.Request
      $o = $q.Headers['Origin']
      $mine = (-not $o) -or ($o -eq $url.TrimEnd('/'))
      switch ($q.Url.AbsolutePath) {
        '/' {
          # sayfa.html iki dili birden tasir: once Turkce, isaretten sonra Ingilizce
          $h = [IO.File]::ReadAllText((Join-Path $PSScriptRoot 'sayfa.html'), $utf8); $k = $h.IndexOf('<!--NEXILE-EN-->')
          if ($k -ge 0) { if ($q.Url.Query -match '[?&]dil=en(&|$)') { $h = $h.Substring($k + 16) } else { $h = $h.Substring(0, $k) } }
          Send $c $h 'text/html; charset=utf-8'
        }
        '/gemler.json' { Send $c ([IO.File]::ReadAllText((Join-Path $PSScriptRoot 'gemler.json'), $utf8)) 'application/json; charset=utf-8' }
        '/build' {
          $u = Get-BuildUrl $q.QueryString['u']
          if (-not $mine -or -not $u) { Send $c 'desteklenmeyen link' 'text/plain; charset=utf-8' 400; break }
          try { Send $c (Get-BuildText $u) 'text/plain; charset=utf-8' } catch { Send $c 'site yanit vermedi' 'text/plain; charset=utf-8' 502 }
        }
        '/agac.json' { Send $c ([IO.File]::ReadAllText((Join-Path $PSScriptRoot 'agac.json'), $utf8)) 'application/json; charset=utf-8' }
        '/resim.json' { Send $c ([IO.File]::ReadAllText((Join-Path $PSScriptRoot 'resim.json'), $utf8)) 'application/json; charset=utf-8' }
        '/pazar.json' { Send $c ([IO.File]::ReadAllText((Join-Path $PSScriptRoot 'pazar.json'), $utf8)) 'application/json; charset=utf-8' }
        '/turkce.json' { Send $c ([IO.File]::ReadAllText((Join-Path $PSScriptRoot 'turkce.json'), $utf8)) 'application/json; charset=utf-8' }
        '/kisisel.json' { $f = Join-Path $PSScriptRoot 'kisisel.json'; Send $c $(if (Test-Path -LiteralPath $f) { [IO.File]::ReadAllText($f, $utf8) } else { '{}' }) 'application/json; charset=utf-8' }
        '/guncel' {
          $y = Find-Yeni ($q.Url.Query -eq '?yenile')
          $r = if ($y) { @{ simdi = $no; yeni = [int]$y.surum; not = [string[]]@($y.not); en = [string[]]@($y.en | Where-Object { $_ }) } } else { @{ simdi = $no } }
          Send $c (ConvertTo-Json -InputObject $r -Compress) 'application/json; charset=utf-8'
        }
        '/guncelle' {
          if ($q.HttpMethod -ne 'POST' -or $o -ne $url.TrimEnd('/')) { Send $c '' 'text/plain' 403; break }
          $hata = ''
          try { Install-Yeni } catch { $hata = [string]$_.Exception.Message }
          if ($hata) { Send $c $hata 'text/plain; charset=utf-8' 500; break }
          Send $c 'tamam' 'text/plain'
          Start-Sleep -Milliseconds 300; $srv.Stop(); $srv.Close(); Restart-Servis; exit
        }
        '/surum' { Send $c $surum 'text/plain; charset=utf-8' }
        '/simge.ico' {
          $b = [IO.File]::ReadAllBytes((Join-Path $PSScriptRoot 'simge.ico'))
          $c.Response.ContentType = 'image/x-icon'; $c.Response.ContentLength64 = $b.Length
          $c.Response.OutputStream.Write($b, 0, $b.Length); $c.Response.Close()
        }
        '/kapan' {
          if ($q.HttpMethod -ne 'POST' -or -not $mine) { Send $c '' 'text/plain' 403; break }
          $bitis = [DateTime]::UtcNow.AddSeconds(7)
          Send $c '' 'text/plain'
        }
        '/kayit' {
          if ($q.HttpMethod -eq 'GET') {
            if ($kayit -and (Test-Path -LiteralPath $kayit)) { Send $c ([IO.File]::ReadAllText($kayit, $utf8)) 'application/json; charset=utf-8' } else { Send $c '{}' 'application/json' }
            break
          }
          if ($q.HttpMethod -ne 'POST' -or $o -ne $url.TrimEnd('/')) { Send $c '' 'text/plain' 403; break }
          if (-not $kayit) { Send $c '' 'text/plain'; break }
          $rd = New-Object IO.StreamReader($q.InputStream, $utf8); $t = $rd.ReadToEnd(); $rd.Dispose()
          if ($t.Length -gt 8000000 -or $t -notmatch '^\{[\s\S]*\}$') { Send $c '' 'text/plain' 400; break }
          [void][IO.Directory]::CreateDirectory($Veri)
          [IO.File]::WriteAllText("$kayit.yeni", $t, $utf8)
          if (Test-Path -LiteralPath $kayit) { [IO.File]::Copy($kayit, "$kayit.yedek", $true) }
          [IO.File]::Copy("$kayit.yeni", $kayit, $true)
          Send $c '' 'text/plain'
        }
        '/online' {
          if ($q.HttpMethod -ne 'POST' -or -not $mine) { Send $c '{}' 'application/json' 403; break }
          $script:online = $q.Url.Query -eq '?1'
          $script:seq = Clip-Seq
          Send $c '{}' 'application/json'
        }
        '/veri' {
          $son = [DateTime]::UtcNow; $bitis = [DateTime]::MaxValue
          $a = [Math]::Min([Math]::Max(0, [int]$q.QueryString['l']), $lines.Count)
          $k = [Math]::Min([Math]::Max(0, [int]$q.QueryString['c']), $clips.Count)
          $r = @{ session = $session; online = $script:online; err = $script:err; clip = $script:clip; nl = $lines.Count; nc = $clips.Count
            lines = [string[]]$lines.GetRange($a, $lines.Count - $a).ToArray(); clips = [string[]]$clips.GetRange($k, $clips.Count - $k).ToArray() }
          Send $c (ConvertTo-Json -InputObject $r -Depth 4 -Compress) 'application/json; charset=utf-8'
        }
        default { Send $c '' 'text/plain' 404 }
      }
    } catch { try { $c.Response.Abort() } catch { } }
  }
  if ($script:online -and [DateTime]::UtcNow -ge $next) {
    try { Read-Log; $script:err = '' } catch { $script:err = 'Log okunamadi: ' + $_.Exception.Message }
    try { Read-Clip } catch { }
    $next = [DateTime]::UtcNow.AddMilliseconds(300)
  }
}
