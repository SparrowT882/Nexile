# Nexile: oyunun Client.txt kaydini ve oyunda Ctrl+C ile kopyalanan esyayi okur.
# Oyuna tus gondermez, oyun dosyasini degistirmez. Internete yalnizca sen build linki yukleyince baglanir. Sayfa esya resimlerini web.poecdn.com adresinden alir.
param([string]$Log, [string]$ClipTest, [string]$Veri, [switch]$App, [switch]$Sessiz, [switch]$Pencere)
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
function Open-Tarayici {
  $exe = Find-Browser
  if ($exe) { try { Start-Process -FilePath $exe -ArgumentList "--app=$url", '--window-size=1140,900'; return } catch { } }
  Start-Process $url
}
# ---- Nexile'in kendi penceresi: Microsoft WebView2. Asagidaki dosyalar Microsoft imzalidir, ozeti tutmayan yuklenmez.
$wv = [ordered]@{
  'Microsoft.Web.WebView2.Core.dll' = '8219A3135436C147F8EB02FB831E99596103EEBC18B6D7B794CA93F4C67018A2'
  'Microsoft.Web.WebView2.WinForms.dll' = 'C48F8D729DC531288D2C53A6241EFFE7922ED1B947850B2442008A945C098C48'
  'WebView2Loader.dll' = 'EB5335EDEAA6F2122C044E82AAB2351DC8C9B4E0FE5E578C71922FB61BE285E7'
}
# Kendi penceresi acilamazsa sebebi veri klasorune yazilir, ayni sebep ayni surumde bir kez gosterilir
function Show-Neden([string]$m) {
  $d = "surum $no, Windows $([Environment]::OSVersion.Version), $m"; $f = Join-Path $Veri 'pencere-hata.txt'
  try {
    [void][IO.Directory]::CreateDirectory($Veri)
    if ((Test-Path -LiteralPath $f) -and ([IO.File]::ReadAllText($f, $utf8)).Contains($d)) { return }
    [IO.File]::AppendAllText($f, $d + [Environment]::NewLine, $utf8)
  } catch { }
  Say ((Dil 'Nexile kendi penceresini açamadı, tarayıcıda açılacak. Sebep:' 'Nexile could not open its own window, it will open in your browser. Reason:') + "`n`n$m")
}
function Test-Wv([string]$a) {
  $f = Join-Path $PSScriptRoot $a
  return (Test-Path -LiteralPath $f) -and (Get-FileHash -LiteralPath $f -Algorithm SHA256).Hash -eq $wv[$a]
}
function Get-Wv {
  if ($env:OS -ne 'Windows_NT' -or $env:PROCESSOR_ARCHITECTURE -ne 'AMD64') { Show-Neden (Dil "64 bit Windows gerekiyor ($env:PROCESSOR_ARCHITECTURE)" "64-bit Windows is needed ($env:PROCESSOR_ARCHITECTURE)"); return $false }
  foreach ($a in $wv.Keys) {
    if (Test-Wv $a) { continue }
    # Eski surumden guncelleyende dosyalar yoktur, bir kez indirilir
    if (-not (Get-Adres)) { Show-Neden "$a"; return $false }
    $t = Join-Path $PSScriptRoot "$a.yeni"
    try {
      [IO.File]::WriteAllBytes($t, (Get-Uzak "pencere/$a"))
      if ((Get-FileHash -LiteralPath $t -Algorithm SHA256).Hash -ne $wv[$a] -or (Get-AuthenticodeSignature -LiteralPath $t).Status -ne 'Valid') { throw (Dil 'dosya doğrulanamadı' 'the file could not be verified') }
      [IO.File]::Copy($t, (Join-Path $PSScriptRoot $a), $true)
    } catch { Show-Neden "$($a): $($_.Exception.Message)"; return $false } finally { if (Test-Path -LiteralPath $t) { [IO.File]::Delete($t) } }
  }
  return $true
}
function Open-Page {
  if ($ClipTest -or $Sessiz) { return }
  if (Get-Wv) {
    $a = '-NoProfile -STA -WindowStyle Hidden -ExecutionPolicy Bypass -File "' + (Join-Path $PSScriptRoot 'servis.ps1') + '" -Pencere'
    if ($Veri) { $a += ' -Veri "' + $Veri + '"' }
    try { Start-Process -FilePath (Get-Process -Id $PID).Path -ArgumentList $a -WindowStyle Hidden; return } catch { }
  }
  Open-Tarayici
}
# Windows'ta WebView2 yoksa Microsoft'un indirme sayfasi acilir. Nexile kurulum dosyasi indirmez ve calistirmaz
function Get-Calisan { try { return [string][Microsoft.Web.WebView2.Core.CoreWebView2Environment]::GetAvailableBrowserVersionString() } catch { return '' } }
function Read-Evet([string]$m) {
  $u = New-Object System.Windows.Forms.Form; $u.TopMost = $true
  try { return [System.Windows.Forms.MessageBox]::Show($u, $m, 'Nexile', 'YesNo', 'Question') -eq 'Yes' } finally { $u.Dispose() }
}
function Install-Calisan {
  $hayir = Join-Path $Veri 'webview2-istemiyorum.txt'
  if (Test-Path -LiteralPath $hayir) { return $false }
  if (Read-Evet (Dil "Nexile'ın kendi penceresinde açılması için Windows'un WebView2 adlı parçası gerekiyor, bu bilgisayarda yok.`n`nMicrosoft'un indirme sayfasını açayım mı? Orada Evergreen Bootstrapper'ı indirip çalıştır, bitince Nexile'ı kapatıp yeniden aç. Hayır dersen Nexile tarayıcıda açılmaya devam eder." "Nexile needs a Windows component called WebView2 to open in its own window, and this PC doesn't have it.`n`nOpen Microsoft's download page? Download and run the Evergreen Bootstrapper there, then close Nexile and open it again. If you choose No, Nexile keeps opening in your browser.")) {
    Start-Process 'https://developer.microsoft.com/microsoft-edge/webview2/#download-section'
  } else {
    try { [IO.File]::WriteAllText($hayir, (Dil 'Yeniden sorulsun istersen bu dosyayi sil.' 'Delete this file to be asked again.')) } catch { }
  }
  return $false
}
function New-Gorunum([string]$adres) {
  $w = New-Object Microsoft.Web.WebView2.WinForms.WebView2
  $w.Dock = 'Fill'; $w.DefaultBackgroundColor = $renk
  $k = New-Object Microsoft.Web.WebView2.WinForms.CoreWebView2CreationProperties
  $k.UserDataFolder = Join-Path $env:LOCALAPPDATA 'Nexile\pencere'
  $w.CreationProperties = $k
  $w.add_CoreWebView2InitializationCompleted({
    param($g, $e)
    if (-not $e.IsSuccess) { $script:olmadi = $true; $script:neden = [string]$e.InitializationException.Message; $form.Close(); return }
    $g.CoreWebView2.Settings.IsStatusBarEnabled = $false
    # Nexile disindaki adresler normal tarayicida acilir
    $g.CoreWebView2.add_NewWindowRequested({
      param($g2, $e2)
      $e2.Handled = $true
      if ($e2.Uri.StartsWith($url + '?mini')) { Open-Mini $e2.Uri } elseif ($e2.Uri -match '^https?://') { Start-Process $e2.Uri }
    })
    $g.CoreWebView2.add_NavigationStarting({
      param($g2, $e2)
      if ($e2.Uri.StartsWith($url) -or $e2.Uri.StartsWith('about:')) { return }
      $e2.Cancel = $true
      if ($e2.Uri -match '^https?://') { Start-Process $e2.Uri }
    })
  })
  $w.Source = [Uri]$adres
  return $w
}
function New-Cerceve([string]$ad) {
  $f = New-Object System.Windows.Forms.Form
  $f.Text = $ad; $f.BackColor = $renk; $f.AutoScaleMode = 'None'; $f.StartPosition = 'Manual'
  $f.Icon = New-Object System.Drawing.Icon (Join-Path $PSScriptRoot 'simge.ico')
  $f.add_HandleCreated({ param($g, $e) $v = 1; try { [void][NexilePencere]::DwmSetWindowAttribute($g.Handle, 20, [ref]$v, 4) } catch { } })
  return $f
}
# Yer ve boyut hatirlanir. Ekran cikarildiysa ana ekrana doner.
function Set-Yer($f, [string]$dosya, [int]$en, [int]$boy, [bool]$kose) {
  $a = [System.Windows.Forms.Screen]::PrimaryScreen.WorkingArea
  $en = [Math]::Min([int]($en * $olcek), $a.Width); $boy = [Math]::Min([int]($boy * $olcek), $a.Height)
  $y = if ($kose) { New-Object System.Drawing.Rectangle (($a.Right - $en - 16), ($a.Top + 60), $en, $boy) } else { New-Object System.Drawing.Rectangle (($a.Left + [int](($a.Width - $en) / 2)), ($a.Top + [int](($a.Height - $boy) / 2)), $en, $boy) }
  $tam = $false
  try {
    $p = ([IO.File]::ReadAllText($dosya)).Split(',')
    $k = New-Object System.Drawing.Rectangle ([int]$p[0]), ([int]$p[1]), ([int]$p[2]), ([int]$p[3])
    if ($k.Width -ge 200 -and $k.Height -ge 200 -and @([System.Windows.Forms.Screen]::AllScreens | Where-Object { $_.WorkingArea.Contains($k.X + 60, $k.Y + 20) }).Count) { $y = $k; $tam = $p[4] -eq '1' }
  } catch { }
  $f.Bounds = $y
  if ($tam) { $f.WindowState = 'Maximized' }
}
function Save-Yer($f, [string]$dosya) {
  try { $b = if ($f.WindowState -eq 'Normal') { $f.Bounds } else { $f.RestoreBounds }; [IO.File]::WriteAllText($dosya, ('{0},{1},{2},{3},{4}' -f $b.X, $b.Y, $b.Width, $b.Height, [int]($f.WindowState -eq 'Maximized'))) } catch { }
}
# Kucuk pencere oyunun ustunde kalir
function Open-Mini([string]$adres) {
  if ($script:mini -and -not $script:mini.IsDisposed) { $script:mini.WindowState = 'Normal'; $script:mini.Activate(); return }
  $script:mini = New-Cerceve (Dil 'Nexile küçük pencere' 'Nexile small window')
  $script:mini.TopMost = $true
  Set-Yer $script:mini $yerMini 360 480 $true
  $script:mini.Controls.Add((New-Gorunum $adres))
  $script:mini.add_FormClosing({ param($g, $e) Save-Yer $g $yerMini })
  $script:mini.Show()
}
if ($Pencere) {
  $script:olmadi = $false; $script:neden = ''; $script:mini = $null
  $benim = $true; $tek = New-Object Threading.Mutex ($false, 'Nexile.Pencere'); try { $benim = $tek.WaitOne(0) } catch [Threading.AbandonedMutexException] { }
  $cagri = New-Object Threading.EventWaitHandle ($false, 'AutoReset', 'Nexile.OneGel')
  # Zaten acik bir pencere varsa ikincisi acilmaz, o one gelir
  if (-not $benim) { [void]$cagri.Set(); exit }
  try {
    Add-Type -AssemblyName System.Windows.Forms, System.Drawing
    Add-Type -TypeDefinition @'
using System; using System.Runtime.InteropServices;
public static class NexilePencere {
  [DllImport("user32.dll")] public static extern bool SetProcessDpiAwarenessContext(IntPtr v);
  [DllImport("shell32.dll")] public static extern int SetCurrentProcessExplicitAppUserModelID([MarshalAs(UnmanagedType.LPWStr)] string id);
  [DllImport("dwmapi.dll")] public static extern int DwmSetWindowAttribute(IntPtr h, int a, ref int v, int n);
}
'@
    try { [void][NexilePencere]::SetProcessDpiAwarenessContext([IntPtr](-4)) } catch { }
    try { [void][NexilePencere]::SetCurrentProcessExplicitAppUserModelID('Nexile') } catch { }
    [System.Windows.Forms.Application]::EnableVisualStyles()
    foreach ($a in 'Microsoft.Web.WebView2.Core.dll', 'Microsoft.Web.WebView2.WinForms.dll') { [void][Reflection.Assembly]::UnsafeLoadFrom((Join-Path $PSScriptRoot $a)) }
    [Microsoft.Web.WebView2.Core.CoreWebView2Environment]::SetLoaderDllFolderPath($PSScriptRoot)
    if (-not (Get-Calisan) -and -not (Install-Calisan)) { Open-Tarayici; exit }
    $renk = [System.Drawing.Color]::FromArgb(23, 21, 17)
    $g0 = [System.Drawing.Graphics]::FromHwnd([IntPtr]::Zero); $olcek = $g0.DpiX / 96; $g0.Dispose()
    if ($Veri) { [void][IO.Directory]::CreateDirectory($Veri) }
    $yer = Join-Path $Veri 'pencere.txt'; $yerMini = Join-Path $Veri 'pencere-mini.txt'
    $form = New-Cerceve 'Nexile'
    Set-Yer $form $yer 1280 900 $false
    $form.Controls.Add((New-Gorunum $url))
    $form.add_FormClosing({ param($g, $e) Save-Yer $g $yer; if ($script:mini -and -not $script:mini.IsDisposed) { $script:mini.Close() } })
    $saat = New-Object System.Windows.Forms.Timer; $saat.Interval = 400
    $saat.add_Tick({ if ($cagri.WaitOne(0)) { if ($form.WindowState -eq 'Minimized') { $form.WindowState = 'Normal' }; $form.TopMost = $true; $form.Activate(); $form.TopMost = $false } })
    $saat.Start()
    [System.Windows.Forms.Application]::Run($form)
  } catch { $script:olmadi = $true; $script:neden = $_.Exception.Message }
  if ($script:olmadi) { Show-Neden $script:neden; Open-Tarayici; exit }
  try { [void](Invoke-WebRequest -Uri ($url + 'kapan') -Method Post -UseBasicParsing -TimeoutSec 4) } catch { }
  exit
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
$rx = New-Object regex('^(\S+ \S+) .*?\[(?:INFO|DEBUG) Client \d+\] ((?:: \S+ \([^)]+\) is now level \d+|: \S+ \([^)]+\) artık \d+\. seviyede|: \S+ has been slain|: \S+ has received .+|: You have received \d+ .+|\[SCENE\] Set Source \[[^(\]][^\]]*\]|Successfully (?:un)?allocated passive skill id: .+|Async connecting to \S+\.login\.\S+|Generating level \d+ area "[^"]+").*)$', 'Compiled')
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

# Mobalytics ve Maxroll rehberi normal tarayicida acilir. Indirme dugmesine kullanici basar, servis sayfanin icini okumaz.
# Yalnizca bu bekleme sirasinda Indirilenler klasorune bakilir ve yalnizca yeni inen build dosyasi alinir.
$bekleme = $null; $alinan = @{}
function Get-Rehber([string]$u) {
  if ($u -match '^(?:https?://)?(?:www\.)?mobalytics\.gg/((?:\w\w_\w\w/)?poe-2/[\w\-/%.]+)') { return 'https://mobalytics.gg/' + $Matches[1] }
  # Maxroll: sayfa dogrudan indirme dugmesinin oldugu bolumde acilir
  if ($u -match '^(?:https?://)?(?:www\.)?maxroll\.gg/(poe2/build-guides/[\w\-]+)') { return 'https://maxroll.gg/' + $Matches[1] + '#build-file-export-header' }
  return $null
}
function Get-Indirilenler {
  if ($ClipTest) { return $env:NEXILE_INDIR }
  $k = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\User Shell Folders'
  $d = try { [Environment]::ExpandEnvironmentVariables((Get-ItemProperty -LiteralPath $k -ErrorAction Stop).'{374DE290-123F-4565-9164-39C4925E467B}') } catch { '' }
  if (-not $d -or -not (Test-Path -LiteralPath $d)) { $d = Join-Path $env:USERPROFILE 'Downloads' }
  return $d
}
# Yalnizca "Indirilenler'de bul" dugmesine basilinca: klasordeki build dosyalari, en yenisi once
function Find-Build {
  $d = Get-Indirilenler; $liste = New-Object System.Collections.ArrayList; $top = 0
  if (-not $d -or -not (Test-Path -LiteralPath $d)) { return ,$liste }
  Add-Type -AssemblyName System.IO.Compression
  foreach ($f in @(Get-ChildItem -LiteralPath $d -File | Where-Object { $_.Extension -in '.zip', '.build' -and $_.Length -gt 0 -and $_.Length -lt 1MB } | Sort-Object LastWriteTimeUtc -Descending | Select-Object -First 80)) {
    try { $b = [IO.File]::ReadAllBytes($f.FullName) } catch { continue }
    if ($f.Extension -eq '.zip') {
      $var = $false
      try { $m = New-Object IO.MemoryStream(, $b); $z = New-Object IO.Compression.ZipArchive($m); $var = [bool]@($z.Entries | Where-Object { $_.Name -like '*.build' }).Count; $z.Dispose() } catch { }
      if (-not $var) { continue }
    }
    $top += $b.Length; if ($top -gt 6MB) { break }
    [void]$liste.Add(@{ ad = $f.Name; b = [Convert]::ToBase64String($b) })
  }
  return ,$liste
}
function Find-Indirilen {
  $d = Get-Indirilenler
  if (-not $bekleme -or -not $d -or -not (Test-Path -LiteralPath $d)) { return $null }
  foreach ($f in @(Get-ChildItem -LiteralPath $d -File | Where-Object { $_.Extension -in '.zip', '.build' -and $_.Length -gt 0 -and $_.Length -lt 5MB -and ($_.LastWriteTimeUtc -gt $bekleme -or $_.CreationTimeUtc -gt $bekleme) } | Sort-Object LastWriteTimeUtc)) {
    $iz = $f.FullName + '|' + $f.Length + '|' + $f.LastWriteTimeUtc.Ticks
    if ($alinan.ContainsKey($iz)) { continue }
    try { $b = [IO.File]::ReadAllBytes($f.FullName) } catch { continue }
    # ZIP ise icinde .build olmali, degilse baska bir indirmedir
    if ($f.Extension -eq '.zip') {
      Add-Type -AssemblyName System.IO.Compression
      $var = $false
      try { $m = New-Object IO.MemoryStream(, $b); $z = New-Object IO.Compression.ZipArchive($m); $var = [bool]@($z.Entries | Where-Object { $_.Name -like '*.build' }).Count; $z.Dispose() } catch { }
      if (-not $var) { continue }
    }
    $alinan[$iz] = 1
    return @{ ad = $f.Name; b = [Convert]::ToBase64String($b) }
  }
  return $null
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
        '/bekle' {
          if ($q.HttpMethod -ne 'POST' -or $o -ne $url.TrimEnd('/')) { Send $c '' 'text/plain' 403; break }
          if ($q.Url.Query -eq '?dur') { $bekleme = $null; Send $c '' 'text/plain'; break }
          $u = Get-Rehber $q.QueryString['u']
          if (-not $u) { Send $c '' 'text/plain' 400; break }
          $bekleme = [DateTime]::UtcNow; $alinan.Clear()
          if (-not $ClipTest) { Start-Process $u }
          Send $c $u 'text/plain'
        }
        '/bul' {
          if ($q.HttpMethod -ne 'POST' -or -not $mine) { Send $c '[]' 'application/json' 403; break }
          $l = Find-Build
          Send $c $(if ($l.Count) { ConvertTo-Json -InputObject @($l.ToArray()) -Depth 3 -Compress } else { '[]' }) 'application/json; charset=utf-8'
        }
        '/indirilen' {
          if (-not $mine) { Send $c '{}' 'application/json' 403; break }
          $r = Find-Indirilen
          Send $c $(if ($r) { ConvertTo-Json -InputObject $r -Compress } else { '{}' }) 'application/json; charset=utf-8'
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
