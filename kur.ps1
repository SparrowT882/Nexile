# Nexile: dosyalari kullanici klasorune kopyalar, masaustu ve Baslat menusu kisayolu yapar.
# Yonetici izni istemez, kayit defterine dokunmaz.
param([switch]$Kaldir)
$ErrorActionPreference = 'Stop'
$ad = 'Nexile'
$yer = Join-Path $env:LOCALAPPDATA 'Nexile'
$prog = Join-Path $yer 'uygulama'
$masa = Join-Path ([Environment]::GetFolderPath('Desktop')) "$ad.lnk"
$menu = Join-Path ([Environment]::GetFolderPath('Programs')) "$ad.lnk"
if ($Kaldir) {
  foreach ($f in $masa, $menu) { if (Test-Path -LiteralPath $f) { Remove-Item -LiteralPath $f } }
  if (Test-Path -LiteralPath $prog) { Remove-Item -LiteralPath $prog -Recurse }
  Write-Host "Kaldirildi. Build ve isaretlerin su klasorde duruyor, istersen onu da sil: $yer"
  return
}
[void][IO.Directory]::CreateDirectory($prog)
# Eski adla (PoE2 Yol Arkadasi) kurulduysa kayitlari buraya alir, eski kisayollari kaldirir. Eski kayit klasoru yedek olarak kalir.
$eski = Join-Path $env:LOCALAPPDATA 'PoE2YolArkadasi'
$eskiVeri = Join-Path $eski 'veri'; $veri = Join-Path $yer 'veri'
if ((Test-Path -LiteralPath $eskiVeri) -and -not (Test-Path -LiteralPath $veri)) { Copy-Item -LiteralPath $eskiVeri -Destination $veri -Recurse }
$eskiAyar = Join-Path $eski 'uygulama\kisisel.json'; $ayar = Join-Path $prog 'kisisel.json'
if ((Test-Path -LiteralPath $eskiAyar) -and -not (Test-Path -LiteralPath $ayar)) { Copy-Item -LiteralPath $eskiAyar -Destination $ayar }
foreach ($f in $masa, $menu) { $e = Join-Path (Split-Path -Parent $f) 'PoE2 Yol Arkadasi.lnk'; if (Test-Path -LiteralPath $e) { Remove-Item -LiteralPath $e } }
foreach ($f in 'servis.ps1', 'sayfa.html', 'agac.json', 'gemler.json', 'resim.json', 'turkce.json', 'pazar.json', 'simge.ico', 'surum.json', 'guncelle.txt', 'kisisel.json', 'LISANSLAR.txt') {
  if (-not (Test-Path -LiteralPath (Join-Path $PSScriptRoot $f))) { continue }
  Copy-Item -LiteralPath (Join-Path $PSScriptRoot $f) -Destination $prog -Force
  Unblock-File -LiteralPath (Join-Path $prog $f)
}
$ps = Join-Path $env:SystemRoot 'System32\WindowsPowerShell\v1.0\powershell.exe'
$sh = New-Object -ComObject WScript.Shell
foreach ($f in $masa, $menu) {
  $k = $sh.CreateShortcut($f)
  $k.TargetPath = $ps
  $k.Arguments = '-NoProfile -STA -WindowStyle Hidden -ExecutionPolicy Bypass -File "' + (Join-Path $prog 'servis.ps1') + '" -App'
  $k.WorkingDirectory = $prog
  $k.IconLocation = (Join-Path $prog 'simge.ico') + ',0'
  $k.WindowStyle = 7
  $k.Description = 'Nexile'
  $k.Save()
}
Write-Host "Kuruldu. Masaustundeki '$ad' simgesinden ac."
Start-Process -FilePath $masa
