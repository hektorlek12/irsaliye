<# :
@echo off
set "BAT=%~f0"
powershell -NoProfile -ExecutionPolicy Bypass -STA -Command "iex (Get-Content -LiteralPath $env:BAT -Raw -Encoding UTF8)"
goto :eof
#>
# İrsaliye Kontrol -> DİA barkod yardımcısı (Windows'un kendi PowerShell'i ile çalışır)
Add-Type -AssemblyName System.Windows.Forms, System.Drawing
Add-Type @"
using System; using System.Text; using System.Collections.Generic; using System.Runtime.InteropServices;
public static class W {
  delegate bool P(IntPtr h, IntPtr l);
  [DllImport("user32.dll")] static extern bool EnumWindows(P p, IntPtr l);
  [DllImport("user32.dll", CharSet=CharSet.Unicode)] static extern int GetWindowText(IntPtr h, StringBuilder s, int n);
  [DllImport("user32.dll")] static extern bool IsWindowVisible(IntPtr h);
  [DllImport("user32.dll")] public static extern IntPtr GetForegroundWindow();
  [DllImport("user32.dll")] public static extern bool SetForegroundWindow(IntPtr h);
  [DllImport("user32.dll")] public static extern bool ShowWindow(IntPtr h, int c);
  [DllImport("user32.dll")] public static extern bool IsIconic(IntPtr h);
  [DllImport("user32.dll")] public static extern bool SetCursorPos(int x, int y);
  [DllImport("user32.dll")] public static extern void mouse_event(int f, int x, int y, int d, int e);
  [DllImport("user32.dll")] public static extern void keybd_event(byte k, byte s, int f, int e);
  [DllImport("user32.dll")] public static extern bool SetProcessDPIAware();
  public static string Title(IntPtr h) { var s = new StringBuilder(512); GetWindowText(h, s, 512); return s.ToString(); }
  public static List<IntPtr> All() { var r = new List<IntPtr>(); EnumWindows((h, l) => { if (IsWindowVisible(h)) r.Add(h); return true; }, IntPtr.Zero); return r; }
}
"@
[void][W]::SetProcessDPIAware()
$klasor = Join-Path $env:APPDATA 'IrsaliyeDia'; New-Item -ItemType Directory -Force $klasor | Out-Null
$ayarDosya = Join-Path $klasor 'ayar.json'; $sifreDosya = Join-Path $klasor 'sifre.txt'
$ayar = @{ deneme = $true }
if (Test-Path $ayarDosya) { (Get-Content $ayarDosya -Raw -Encoding UTF8 | ConvertFrom-Json).psobject.Properties | ForEach-Object { $ayar[$_.Name] = $_.Value } }
function Kaydet { $ayar | ConvertTo-Json | Set-Content $ayarDosya -Encoding UTF8 }
function Bul($desen) { foreach ($h in [W]::All()) { if ([W]::Title($h) -match $desen) { return $h } }; return $null }
function Mesaj($m) { [void][System.Windows.Forms.MessageBox]::Show($m, 'Barkod yardımcısı', 'OK', 'Information', 'Button1', 'ServiceNotification') }
function One($h) {
  if ([W]::IsIconic($h)) { [void][W]::ShowWindow($h, 9) }
  [W]::keybd_event(0x12,0,0,0); [void][W]::SetForegroundWindow($h); [W]::keybd_event(0x12,0,2,0); Start-Sleep -Milliseconds 400
}
# Yalnızca DİA pencereleri öndeyken tıklar ve yazar
function Kontrol { $t = [W]::Title([W]::GetForegroundWindow()); if ($t -notmatch 'D[İI]A|SCF2300|ETK1202|RPR4200|Uyar' -and $t -ne $ayar.kilitBaslik) { throw "DİA önde değil ($t)" } }
function Tikla($ad) {
  Kontrol; $n = $ayar[$ad]; if (-not $n) { throw "'$ad' noktası tanıtılmamış (K tuşu)" }
  [void][W]::SetCursorPos($n[0], $n[1]); [W]::mouse_event(2,0,0,0,0); [W]::mouse_event(4,0,0,0,0); Start-Sleep -Milliseconds 450
}
function Tus($k) { Kontrol; [System.Windows.Forms.SendKeys]::SendWait($k); Start-Sleep -Milliseconds 150 }
function Yaz($m) { Tus ([regex]::Replace($m, '[+^%~(){}\[\]]', '{$0}')) }
function YaziVar($ad) {
  $n = $ayar[$ad]; $b = New-Object System.Drawing.Bitmap 140, 14; $g = [System.Drawing.Graphics]::FromImage($b)
  $g.CopyFromScreen($n[0] - 70, $n[1] - 7, 0, 0, $b.Size); $var = $false
  for ($y = 0; $y -lt 14; $y += 2) { for ($x = 0; $x -lt 140; $x += 3) { if ($b.GetPixel($x, $y).G -lt 160) { $var = $true } } }
  $g.Dispose(); $b.Dispose(); return $var
}
function Nokta($ad, $aciklama) {
  Write-Host "`n$aciklama" -ForegroundColor Cyan
  Write-Host "Fareyi 6 saniye içinde oraya götürüp bekleyin (atlamak için fareyi ekranın sol üst köşesine götürün)."
  for ($i = 6; $i -gt 0; $i--) { Write-Host -NoNewline "$i "; Start-Sleep 1 }
  $p = [System.Windows.Forms.Cursor]::Position
  if ($p.X -lt 5 -and $p.Y -lt 5) { $ayar.Remove($ad) } else { $ayar[$ad] = @($p.X, $p.Y); [console]::Beep(900,150) }
}
function Tanit {
  Nokta 'stok' 'İsteğe bağlı: Stok-Malzeme Listesi sekmesi ya da onu açan düğme'
  Nokta 'parca' 'Stok listesinde Parça No üstündeki sarı arama kutusu'
  Nokta 'satir1' 'Listede 1. satırın Parça No hücresi'
  Nokta 'satir2' 'Listede 2. satırın Parça No hücresi'
  Nokta 'diger' 'Alttaki Diğer düğmesi'
  Nokta 'barkod' 'Diğer menüsünü açın: Barkod Bas'
  Nokta 'miktar' 'Uyarı penceresinde Miktar=1'
  Nokta 'adet' 'Etiket ekranında Basım adedi hücresi'
  Nokta 'alan1' 'Alan 1 hücresi'
  Nokta 'yazdir' 'Alttaki Yazdır düğmesi'
  Nokta 'onay' 'Yazıcı Ayarları penceresinde Yazdır'
  Nokta 'vazgec' 'Etiket ekranında Vazgeç'
  Kaydet; Write-Host "Noktalar kaydedildi." -ForegroundColor Green
}
function Sifre {
  $s = Read-Host 'DİA parolası (bu bilgisayarda şifrelenerek saklanır)' -AsSecureString
  $s | ConvertFrom-SecureString | Set-Content $sifreDosya
}
function Kilit {
  Write-Host 'DİA ekranını şimdi kilitleyin.'
  Nokta 'kilitKutu' 'Kilit ekranındaki parola kutusu'
  $ayar.kilitBaslik = [W]::Title([W]::GetForegroundWindow()); Kaydet
  Write-Host "Kilit penceresi: $($ayar.kilitBaslik)"; Sifre
}
function KilitAc {
  if (-not $ayar.kilitBaslik -or -not (Test-Path $sifreDosya)) { return }
  $h = Bul ('^' + [regex]::Escape($ayar.kilitBaslik) + '$'); if (-not $h) { return }
  One $h
  if ([W]::Title([W]::GetForegroundWindow()) -ne $ayar.kilitBaslik) { throw 'Kilit penceresi öne gelmedi' }
  $once = $ayar.kilitBaslik -notmatch 'SCF2300|ETK1202'
  if (-not $once) { return }
  Tikla 'kilitKutu'; Tus '^a'
  $p = [Runtime.InteropServices.Marshal]::PtrToStringBSTR([Runtime.InteropServices.Marshal]::SecureStringToBSTR((Get-Content $sifreDosya | ConvertTo-SecureString)))
  Yaz $p; Tus '{ENTER}'; Start-Sleep 3
}
function Bekle($desen) { for ($i = 0; $i -lt 40; $i++) { $h = Bul $desen; if ($h) { return $h }; Start-Sleep -Milliseconds 200 }; throw "Pencere açılmadı: $desen" }
function Bas($kod, $adet) {
  $uygulama = [W]::GetForegroundWindow()
  try {
    KilitAc
    $h = Bul 'SCF2300'
    if (-not $h) {
      $d = Bul 'D[İI]A -'; if (-not $d) { throw 'DİA açık değil' }
      One $d; Tikla 'stok'; Start-Sleep 2; $h = Bekle 'SCF2300'
    }
    One $h; [void][W]::ShowWindow($h, 3); Start-Sleep -Milliseconds 400
    Tikla 'parca'; Tus '^a'; Tus '{DEL}'; Yaz $kod; Tus '{ENTER}'; Start-Sleep 2
    if (-not (YaziVar 'satir1')) { throw "$kod bulunamadı" }
    if (YaziVar 'satir2') { throw "$kod için birden fazla sonuç var, basılmadı" }
    Tikla 'satir1'; Tikla 'diger'; Tikla 'barkod'
    [void](Bekle 'Uyar'); Tikla 'miktar'; [void](Bekle 'ETK1202'); Start-Sleep -Milliseconds 500
    Tikla 'adet'; Tus '^a'; Yaz "$adet"; Tus '{TAB}'
    Tikla 'alan1'; Tus '^a'; Yaz '1'; Tus '{TAB}'
    Tikla 'yazdir'; [void](Bekle 'RPR4200')
    if ($ayar.deneme) { Mesaj "DENEME: $kod için $adet adet hazır, yazdırılmadı. Doğruysa yardımcı penceresinde D tuşuna basın."; return }
    Tikla 'onay'; Start-Sleep 3; Tikla 'vazgec'
    One $uygulama
  } catch { Mesaj "Barkod basılmadı: $($_.Exception.Message)" }
}
if (-not $ayar.parca) { Write-Host 'İlk kurulum: DİA açık olsun.'; Tanit; Sifre }
function Menu { Write-Host "`nHAZIR. Deneme modu: $(if ($ayar.deneme) {'AÇIK'} else {'kapalı'})`nK=noktaları tanıt  L=kilit ekranı  S=parola  D=deneme aç/kapat  B=Windows ile başlat" }
Menu; $son = ''
while ($true) {
  Start-Sleep -Milliseconds 300
  if ([console]::KeyAvailable) {
    switch ([console]::ReadKey($true).Key) {
      'K' { Tanit } 'L' { Kilit } 'S' { Sifre }
      'D' { $ayar.deneme = -not $ayar.deneme; Kaydet }
      'B' { Copy-Item -LiteralPath $env:BAT (Join-Path ([Environment]::GetFolderPath('Startup')) 'dia-yardimci.bat') -Force; Write-Host 'Bilgisayar açılınca kendisi başlayacak.' }
    }
    Menu
  }
  foreach ($h in [W]::All()) {
    if ([W]::Title($h) -match '#BAS;([A-Z0-9]+);(\d+);(\d+)#') {
      $m = $Matches
      if ($m[3] -ne $son) { $son = $m[3]; Write-Host "$($m[1]) - $($m[2]) adet"; Bas $m[1] $m[2] }
      break
    }
  }
}
