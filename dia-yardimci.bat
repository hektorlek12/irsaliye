<# :
@echo off
set "BAT=%~f0"
powershell -NoProfile -ExecutionPolicy Bypass -STA -Command "iex (Get-Content -LiteralPath $env:BAT -Raw -Encoding UTF8)"
goto :eof
#>
# İrsaliye Kontrol - DİA barkod yardımcısı. Fare kullanmaz, yalnızca klavye kısayolları.
$URL = 'https://uqnsvhcbbculewlkqzur.supabase.co'
$KEY = 'sb_publishable_IRd37HbDDA23klt-wuRAoQ_YM7o03tc'
[Net.ServicePointManager]::SecurityProtocol = 'Tls12'
Add-Type -AssemblyName System.Windows.Forms, UIAutomationClient, UIAutomationTypes, System.Drawing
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
  [DllImport("user32.dll")] public static extern bool SetProcessDPIAware();
  [DllImport("user32.dll")] public static extern IntPtr GetLastActivePopup(IntPtr h);
  [DllImport("user32.dll")] public static extern int GetWindowThreadProcessId(IntPtr h, out int pid);
  [DllImport("user32.dll")] public static extern void keybd_event(byte k, byte s, int f, int e);
  public static string Title(IntPtr h) { var s = new StringBuilder(512); GetWindowText(h, s, 512); return s.ToString(); }
  public static List<IntPtr> All() { var r = new List<IntPtr>(); EnumWindows((h, l) => { if (IsWindowVisible(h)) r.Add(h); return true; }, IntPtr.Zero); return r; }
}
"@
$dir = Join-Path $env:APPDATA 'IrsaliyeDia'; $ps1 = Join-Path $dir 'yardimci.ps1'; $cfg = Join-Path $dir 'ayar.xml'
$pc = ($env:COMPUTERNAME -replace '[^A-Za-z0-9_-]', '_')
function Gizli($s) { ConvertTo-SecureString $s -AsPlainText -Force }
function Acik($s) { [Runtime.InteropServices.Marshal]::PtrToStringBSTR([Runtime.InteropServices.Marshal]::SecureStringToBSTR($s)) }
function Mesaj($m) { [void][System.Windows.Forms.MessageBox]::Show($m, 'Barkod yardımcısı', 'OK', 'Information', 'Button1', 'ServiceNotification') }
function Baslik { [W]::Title([W]::GetForegroundWindow()) }

# ---- ARKA PLANDA ÇALIŞMA ----
$script:jeton = $null; $script:uid = $null; $script:bitis = [DateTime]::MinValue
function Giris {
  if ($script:jeton -and (Get-Date) -lt $script:bitis) { return }
  $govde = @{ email = $c.mail; password = (Acik $c.sifre) } | ConvertTo-Json
  $r = Invoke-RestMethod -Method Post "$URL/auth/v1/token?grant_type=password" -Headers @{ apikey = $KEY } -ContentType 'application/json; charset=utf-8' -Body ([Text.Encoding]::UTF8.GetBytes($govde))
  $script:jeton = $r.access_token; $script:uid = $r.user.id; $script:bitis = (Get-Date).AddSeconds($r.expires_in - 120)
}
function Basliklar { @{ apikey = $KEY; Authorization = "Bearer $($script:jeton)" } }
function Yukle($yol, $obj) { $h = Basliklar; $h['x-upsert'] = 'true'; $h['cache-control'] = 'max-age=0'
  Invoke-RestMethod -Method Post "$URL/storage/v1/object/pdf/$yol" -Headers $h -ContentType 'application/json' -Body ([Text.Encoding]::UTF8.GetBytes(($obj | ConvertTo-Json -Compress))) | Out-Null }
function Liste($klasor) { $b = @{ prefix = $klasor; limit = 20; sortBy = @{ column = 'name'; order = 'asc' } } | ConvertTo-Json
  $r = Invoke-RestMethod -Method Post "$URL/storage/v1/object/list/pdf" -Headers (Basliklar) -ContentType 'application/json' -Body $b; @($r | Where-Object { $_.name -like '*.json' }) }
function Indir($yol) { $r = Invoke-WebRequest "$URL/storage/v1/object/authenticated/pdf/$yol" -Headers (Basliklar) -UseBasicParsing; [Text.Encoding]::UTF8.GetString($r.RawContentStream.ToArray()) | ConvertFrom-Json }
function Sil($yol) { Invoke-RestMethod -Method Delete "$URL/storage/v1/object/pdf/$yol" -Headers (Basliklar) | Out-Null }

[void][W]::SetProcessDPIAware()
# ---- TIKLAMA NOKTALARI ----
function Nokta($n, $ad, $aciklama) {
  Write-Host "`n$aciklama" -ForegroundColor Cyan
  $null = Read-Host 'Hazır olunca Enter; sonra 8 saniye içinde DİA üzerinde fareyi oraya götürüp bekleyin'
  for ($i = 8; $i -gt 0; $i--) { Write-Host -NoNewline "$i "; Start-Sleep 1 }
  $p = [System.Windows.Forms.Cursor]::Position; $n[$ad] = @($p.X, $p.Y); [console]::Beep(900, 200); Write-Host 'kaydedildi' -ForegroundColor Green
}
$NOKTALAR = @(
  @('parca', '1) Stok listesinde PARÇA NO sütununun üstündeki arama kutusu'),
  @('kart', '2) KART KODU sütununun üstündeki arama kutusu'),
  @('satir1', '3) Listede 1. satırın Parça No hücresi'),
  @('satir2', '4) Listede 2. satırın Parça No hücresi'),
  @('diger', '5) Alttaki DİĞER düğmesi'),
  @('barkod', '6) Diğer menüsünü açın: BARKOD BAS'),
  @('miktar', '7) Uyarı penceresinde MİKTAR=1'),
  @('adet', '8) Etiket ekranında BASIM ADEDİ hücresi'),
  @('alan1', '9) ALAN 1 hücresi'),
  @('yazdir', '10) Alttaki YAZDIR düğmesi'),
  @('onay', '11) Yazıcı Ayarları penceresinde YAZDIR'),
  @('vazgec', '12) Etiket ekranında VAZGEÇ'),
  @('vazgec2', '13) 12. adımdan sonra açılan ikinci barkod penceresinde VAZGEÇ'),
  @('tasarim', '14) Etiket ekranında ETİKET TASARIMI kutusu'),
  @('kucuk1', '15) KÜÇÜK ETİKET: Yazıcı Ayarları penceresinde 1. tıklama (yazıcı adı kutusunun oku)'),
  @('kucuk2', '16) KÜÇÜK ETİKET: 2. tıklama (açılan listede küçük etiket yazıcısı; liste açık olsun)'),
  @('buyuk1', '17) BÜYÜK ETİKET: Yazıcı Ayarları penceresinde 1. tıklama (yazıcı adı kutusunun oku)'),
  @('buyuk2', '18) BÜYÜK ETİKET: 2. tıklama (açılan listede büyük etiket yazıcısı; liste açık olsun)')
)
function Eksik($n) { @(0..($NOKTALAR.Count - 1) | Where-Object { -not $n[$NOKTALAR[$_][0]] }) }
function Tanit($n, $siralar) { foreach ($i in $siralar) { Nokta $n $NOKTALAR[$i][0] $NOKTALAR[$i][1] } }
function AyarOku {
  $a = Import-Clixml $cfg
  # eski sürüm noktaları bir listenin içine kaydediyordu; asıl tabloyu çıkar
  $t = @($a.n) | Where-Object { $_ -is [System.Collections.IDictionary] } | Select-Object -Last 1
  $a.n = if ($t) { $t } else { @{} }
  return $a
}

# ---- KURULUM (yalnızca bir kez) ----
if (-not $PSCommandPath) {
  New-Item -ItemType Directory -Force $dir | Out-Null
  Write-Host 'İRSALİYE KONTROL - BARKOD YARDIMCISI KURULUMU' -ForegroundColor Cyan
  $c = $null
  if (Test-Path $cfg) {
    if ((Read-Host 'Kayıtlı ayarlar var. Korumak için Enter, sıfırdan kurmak için s yazın') -ne 's') { $c = AyarOku }
  }
  if (-not $c) { $c = @{ mail = Read-Host 'Sitedeki e-posta adresiniz'; sifre = Read-Host 'Site şifreniz' -AsSecureString; dia = Read-Host 'DİA parolanız (boş bırakıp sitede de girebilirsiniz)' -AsSecureString; kilit = ''; n = @{} } }
  $eksik = Eksik $c.n
  if ($eksik.Count) {
    Write-Host "`nŞimdi tıklanacak yerleri göstereceksiniz. DİA'da stok listesi açık ve pencere büyütülmüş olsun." -ForegroundColor Yellow
    Tanit $c.n $eksik
  }
  Write-Host 'Siteye bağlanılıyor...'
  try { Giris; Yukle "$($script:uid)/cihaz/$pc.json" @{ t = (Get-Date).ToString('o') }; Write-Host "BAĞLANDI. Bu bilgisayarın adı: $pc" -ForegroundColor Green }
  catch {
    Write-Host "BAĞLANILAMADI: $($_.Exception.Message) $($_.ErrorDetails.Message)" -ForegroundColor Red
    Write-Host 'E-posta ve site şifresini kontrol edin. Bu ekranın fotoğrafını çekin.'
    Read-Host 'Kapatmak için Enter'; return
  }
  $c | Export-Clixml $cfg
  Get-Content -LiteralPath $env:BAT -Raw -Encoding UTF8 | Set-Content -LiteralPath $ps1 -Encoding UTF8
  Remove-Item Env:BAT
  Get-CimInstance Win32_Process -Filter "Name='powershell.exe'" | Where-Object { $_.CommandLine -like '*IrsaliyeDia*yardimci.ps1*' } | ForEach-Object { Stop-Process -Id $_.ProcessId -Force }
  $arg = "-NoProfile -WindowStyle Hidden -ExecutionPolicy Bypass -STA -File `"$ps1`""
  $k = (New-Object -ComObject WScript.Shell).CreateShortcut((Join-Path ([Environment]::GetFolderPath('Startup')) 'IrsaliyeDia.lnk'))
  $k.TargetPath = 'powershell.exe'; $k.Arguments = $arg; $k.WindowStyle = 7; $k.Save()
  Start-Process powershell.exe -ArgumentList $arg -WindowStyle Hidden
  $t = (New-Object -ComObject WScript.Shell).CreateShortcut((Join-Path ([Environment]::GetFolderPath('Desktop')) 'DIA Barkod Test.lnk'))
  $t.TargetPath = 'powershell.exe'; $t.Arguments = "-NoProfile -ExecutionPolicy Bypass -STA -File `"$ps1`" test"; $t.Save()
  Start-Sleep 2
  Mesaj "Kurulum tamam. Bu bilgisayar sitede '$pc' adıyla görünecek ve Windows her açıldığında kendiliğinden çalışacak."
  return
}

if ($args -notcontains 'test') { $tek = New-Object Threading.Mutex($false, 'IrsaliyeDiaYardimci'); try { if (-not $tek.WaitOne(3000)) { return } } catch {} }
$c = AyarOku

# ---- DİA ----
function Bul($desen) { foreach ($h in [W]::All()) { if ([W]::Title($h) -match $desen) { return $h } }; return $null }
function One($h) { if ([W]::IsIconic($h)) { [void][W]::ShowWindow($h, 9) }
  [W]::keybd_event(0x12,0,0,0); [void][W]::SetForegroundWindow($h); [W]::keybd_event(0x12,0,2,0); Start-Sleep -Milliseconds 150 }
$script:diaPid = 0
# HIZ AYARI: DİA yetişemezse 1.5 ya da 2 yapın (bütün beklemeler o kadar uzar)
$YAVAS = 1.0
function Uyu($ms) { Start-Sleep -Milliseconds ([int]($ms * $YAVAS)) }
# öndeki pencere DİA'ya mı ait: başlığından ya da aynı programdan olmasından anlaşılır
function DiaOnde { $h = [W]::GetForegroundWindow()
  ([W]::Title($h) -match 'D[İI]A|SCF2300|ETK1202|RPR4200|Uyar|Barkod') -or ($script:diaPid -and (Surec $h) -eq $script:diaPid) }
function Tus($k, $kez = 1, $bekle = 60) {
  for ($i = 0; $i -lt $kez; $i++) {
    if (-not (DiaOnde)) { throw "DİA önde değil, durduruldu" }
    [System.Windows.Forms.SendKeys]::SendWait($k); Uyu $bekle
  }
}
# yapıştırmak yerine klavyeden yazar (DİA kutuları yapıştırmayı almayabiliyor)
# harfler tek tek gönderilir; hepsi birden gidince DİA sondakini kaçırabiliyor
function Yaz($m) { foreach ($h in ([string]$m).ToCharArray()) { Tus ([regex]::Replace([string]$h, '[+^%~(){}\[\]]', '{$0}')) 1 50 }; Uyu 150 }
# kutudaki eski yazıyı siler (DİA hücrelerinde Ctrl+A seçmiyor, yeni rakam eskisine ekleniyordu)
function Temizle { Tus '{END}'; Tus '{BACKSPACE 40}' }
# ekran arama kutusu (Ctrl+T) yapıştırmayı kabul ediyor
function Yapistir($m) { [System.Windows.Forms.Clipboard]::SetText([string]$m); Tus '^v' }
# Kilit penceresi: parola kutusu olan ya da ekran kodu ([SCF2300] gibi) taşımayan DİA penceresi
function Surec($h) { $p = 0; [void][W]::GetWindowThreadProcessId($h, [ref]$p); $p }
function DiaPencere { foreach ($h in [W]::All()) { if ([W]::Title($h) -match 'D[İI]A') {
  if ((Get-Process -Id (Surec $h)).ProcessName -notmatch 'chrome|msedge|firefox|explorer|powershell|notepad|WindowsTerminal|OpenConsole|conhost') { return $h } } }; return $null }
function ParolaKutusu($h) { try {
  $kosul = New-Object System.Windows.Automation.PropertyCondition([System.Windows.Automation.AutomationElement]::IsPasswordProperty, $true)
  [System.Windows.Automation.AutomationElement]::FromHandle($h).FindFirst([System.Windows.Automation.TreeScope]::Descendants, $kosul) } catch { $null } }
function KilitPenceresi {
  $ana = DiaPencere; if (-not $ana) { return $null }
  One $ana
  $on = [W]::GetForegroundWindow()
  if ((Surec $on) -ne (Surec $ana)) { $on = [W]::GetLastActivePopup($ana) }
  $t = [W]::Title($on)
  if (ParolaKutusu $on) { return $on }
  if ($t -match 'Kilit|Giriş|Oturum|Şifre|Parola') { return $on }
  if ($t -notmatch '\[[A-Z]{3}\d{4}\]|Uyar|Yazıcı|Hata') { return $on }
  return $null
}
function KilitAc {
  $h = KilitPenceresi; if (-not $h) { return }
  if ($c.dia.Length -eq 0) { throw 'DİA kilitli ama parola kayıtlı değil. Sitede Ayarlar bölümünden girin.' }
  One $h
  if ((Surec ([W]::GetForegroundWindow())) -ne (Surec $h)) { throw 'DİA kilit penceresi öne gelmedi' }
  $kutu = ParolaKutusu $h; if ($kutu) { try { $kutu.SetFocus() } catch {} }
  [System.Windows.Forms.SendKeys]::SendWait([regex]::Replace((Acik $c.dia), '[+^%~(){}\[\]]', '{$0}')); Start-Sleep -Milliseconds 300
  for ($i = 0; $i -lt 3; $i++) { [System.Windows.Forms.SendKeys]::SendWait('{ENTER}'); Start-Sleep -Milliseconds 900 }
  Start-Sleep 3
  if (ParolaKutusu ([W]::GetForegroundWindow())) { throw 'DİA kilidi açılmadı, parolayı kontrol edin' }
}
# parolayı sitede yalnızca bu bilgisayarın açabileceği anahtar
$rsa = New-Object Security.Cryptography.RSACryptoServiceProvider 2048
if ($c.rsa) { $rsa.FromXmlString((Acik $c.rsa)) } else { $c.rsa = Gizli $rsa.ToXmlString($true); $c | Export-Clixml $cfg }
function B64($b) { [Convert]::ToBase64String($b).TrimEnd('=').Replace('+','-').Replace('/','_') }
$acikAnahtar = $rsa.ExportParameters($false)
function ParolaKaydet($veri) {
  $c.dia = Gizli ([Text.Encoding]::UTF8.GetString($rsa.Decrypt([Convert]::FromBase64String($veri), $true))); $c | Export-Clixml $cfg
  return "DİA parolası $pc bilgisayarına kaydedildi"
}
function Tikla($ad, $kez = 1) {
  if (-not (DiaOnde)) { throw "DİA önde değil, '$ad' tıklanmadı" }
  $p = $c.n[$ad]; if (-not $p) { throw "'$ad' noktası tanıtılmamış" }
  Write-Host "  tıklanıyor: $ad"
  [void][W]::SetCursorPos($p[0], $p[1]); Uyu 40
  for ($i = 0; $i -lt $kez; $i++) { [W]::mouse_event(2,0,0,0,0); [W]::mouse_event(4,0,0,0,0); Start-Sleep -Milliseconds 60 }
  Uyu 200
}
function YaziVar($ad) {
  $p = $c.n[$ad]; $b = New-Object System.Drawing.Bitmap 120, 12; $g = [System.Drawing.Graphics]::FromImage($b)
  $g.CopyFromScreen($p[0] - 60, $p[1] - 6, 0, 0, $b.Size); $var = $false
  for ($y = 0; $y -lt 12; $y += 2) { for ($x = 0; $x -lt 120; $x += 3) { if ($b.GetPixel($x, $y).G -lt 160) { $var = $true } } }
  $g.Dispose(); $b.Dispose(); return $var
}
function Bekle($desen, $ad) { for ($i = 0; $i -lt 100; $i++) { if (Bul $desen) { Uyu 250; return }; Start-Sleep -Milliseconds 100 }; throw "$ad açılmadı" }
# Ctrl+W: yalnızca bizim açtığımız stok listesi öndeyken
function SekmeKapat {
  for ($i = 0; $i -lt 25; $i++) { if ((Baslik) -match 'SCF2300') { Tus '^w' 1 300; return $true }; Start-Sleep -Milliseconds 100 }
  return $false
}
function Bas($k) {
  if ($k.kod -notmatch '^[A-ZÇĞİÖŞÜ0-9 .\-/]{1,40}$' -or [int]$k.adet -lt 1 -or [int]$k.adet -gt 200) { throw 'Geçersiz komut' }
  if ($k.boyut -ne 'kucuk' -and $k.boyut -ne 'buyuk') { throw 'Etiket boyutu gelmedi. Sitedeki index.html dosyasını güncelleyip sayfayı yenileyin.' }
  $boyutAdi = if ($k.boyut -eq 'buyuk') { 'büyük' } else { 'küçük' }
  $eksik = Eksik $c.n
  if ($eksik.Count) { throw "Tanıtılmamış nokta var: $(($eksik | ForEach-Object { $_ + 1 }) -join ', '). Kurulumu tekrar çalıştırın." }
  KilitAc
  # hangi ekran açık olursa olsun: yeni sekmede temiz bir stok listesi
  $d = DiaPencere; if (-not $d) { throw 'DİA açık değil' }
  $script:diaPid = Surec $d
  One $d; [void][W]::ShowWindow($d, 3); Uyu 150
  Tus '^t' 1 900; Yapistir 'scf2300'; Uyu 700; Tus '{DOWN}' 3 250; Tus '{ENTER}' 1 300
  Bekle 'SCF2300' 'Stok listesi'
  $h = Bul 'SCF2300'
  [void][W]::ShowWindow($h, 3); Uyu 600
  $kutu = if ($k.tur -eq 'stok') { 'kart' } else { 'parca' }
  $diger = if ($kutu -eq 'kart') { 'parca' } else { 'kart' }
  Tikla $diger 2; Temizle          # öbür arama kutusunda eski yazı kalmasın
  Tikla $kutu 2; Temizle; Yaz $k.kod; Tus '{ENTER}' 1 500
  # süzme bitene kadar bekle: tek satır kalınca hemen devam eder (en çok 3 saniye)
  for ($i = 0; $i -lt 25; $i++) { if ((YaziVar 'satir1') -and -not (YaziVar 'satir2')) { break }; Uyu 100 }
  if (-not (YaziVar 'satir1')) { [void](SekmeKapat); throw "$($k.kod) bulunamadı" }
  if (YaziVar 'satir2') { [void](SekmeKapat); throw "$($k.kod) için birden fazla sonuç var, basılmadı" }
  Tikla 'satir1'; Tikla 'diger'; Tikla 'barkod'
  Bekle 'Uyar' 'Miktar penceresi'; Tikla 'miktar'; Bekle 'ETK1202' 'Etiket ekranı'
  # etiket tasarımı: küçük için K, büyük için B
  Tikla 'tasarim' 2; Temizle; Tus $(if ($k.boyut -eq 'buyuk') { 'b' } else { 'k' }) 1 300; Tus '{ENTER}' 1 700
  Tikla 'adet' 2; Temizle; Yaz $k.adet; Tus '{TAB}'
  Tikla 'alan1' 2; Temizle; Yaz '1'; Tus '{TAB}'
  # yazıcı penceresi: boyuta göre yazıcıyı iki tıklamayla seç
  Tikla 'yazdir'; Bekle 'RPR4200' 'Yazıcı penceresi'
  Tikla "$($k.boyut)1"; Uyu 300; Tikla "$($k.boyut)2"; Uyu 400
  if ($k.deneme) {
    # deneme: yazdırmadan pencereyi kapat
    Tus '{ESC}' 1 700
    if ((Baslik) -match 'RPR4200') { Tus '%{F4}' 1 700 }
    if (Bul 'RPR4200') { throw 'Deneme: yazıcı penceresi kapanmadı, elle kapatın' }
  } else {
    Tikla 'onay'
    for ($i = 0; $i -lt 100 -and (Bul 'RPR4200'); $i++) { Start-Sleep -Milliseconds 100 }; Uyu 500
  }
  $sonuc = if ($k.deneme) { "Deneme tamam: $($k.kod), $boyutAdi etiket, yazdırılmadı" } else { "$($k.kod), $($k.adet) adet $boyutAdi etiket basıldı" }
  # 12: etiket ekranı, 13: ikinci pencere, 14: Ctrl+W
  try {
    Tikla 'vazgec'; Uyu 300
    Tikla 'vazgec2'; Uyu 300
    if (-not (SekmeKapat)) { throw 'stok listesi öne gelmedi' }
  } catch { $sonuc += ". Ama pencereler kapatılamadı: $($_.Exception.Message)" }
  return $sonuc
}

# ---- TEST PENCERESİ (masaüstündeki kısayol): siteye gerek kalmadan dener ----
if ($args -contains 'test') {
  $eksik = Eksik $c.n
  if ($eksik.Count) { Write-Host 'Eksik noktalar var, önce onları gösterin.' -ForegroundColor Yellow; Tanit $c.n $eksik; $c | Export-Clixml $cfg }
  while ($true) {
    $kod = Read-Host "`nParça numarası (tüm noktalar için n, tek nokta için n13 gibi, çıkmak için boş Enter)"
    if (-not $kod) { break }
    if ($kod -match '^n(\d*)$') {
      $no = [int]('0' + $Matches[1])
      if ($no -gt $NOKTALAR.Count) { Write-Host "Nokta numarası 1 ile $($NOKTALAR.Count) arasında olmalı"; continue }
      $secim = if ($no) { @($no - 1) } else { @(0..($NOKTALAR.Count - 1)) }
      Tanit $c.n $secim; $c | Export-Clixml $cfg; continue
    }
    $tur = if ($kod.Contains('-')) { 'stok' } else { 'parca' }
    $boyut = if ((Read-Host 'Boyut: küçük için k, büyük için b') -eq 'b') { 'buyuk' } else { 'kucuk' }
    try { Write-Host (Bas @{ kod = $kod.ToUpper(); adet = 1; tur = $tur; boyut = $boyut; deneme = $true }) -ForegroundColor Green }
    catch { Write-Host "TAKILDI: $($_.Exception.Message)" -ForegroundColor Red }
  }
  return
}

$son = [DateTime]::MinValue; $onceki = Get-Date; $temizle = $true
while ($true) {
  try {
    Giris
    if (((Get-Date) - $onceki).TotalSeconds -gt 20) { $temizle = $true }   # uykudan dönüş: eski komutları basma
    $onceki = Get-Date
    if (((Get-Date) - $son).TotalSeconds -gt 30) { Yukle "$($script:uid)/cihaz/$pc.json" @{ t = (Get-Date).ToString('o'); n = (B64 $acikAnahtar.Modulus); e = (B64 $acikAnahtar.Exponent) }; $son = Get-Date }
    $klasor = "$($script:uid)/komut/$pc"
    foreach ($f in (Liste $klasor)) {
      $yol = "$klasor/$($f.name)"
      if ($temizle) { Sil $yol; continue }
      $k = Indir $yol; Sil $yol          # önce sil: aynı etiket iki kez basılmaz
      try { $c = AyarOku; $m = if ($k.tur -eq 'sifre') { ParolaKaydet $k.veri } else { Bas $k } } catch { $m = "Basılamadı: $($_.Exception.Message)" }
      Yukle "$($script:uid)/sonuc/$($k.id).json" @{ mesaj = $m }
      Add-Content (Join-Path $dir 'gunluk.txt') "$(Get-Date -Format s) $m" -Encoding UTF8
      $onceki = Get-Date
    }
    $temizle = $false
  } catch { $script:jeton = $null; Add-Content (Join-Path $dir 'gunluk.txt') "$(Get-Date -Format s) HATA $($_.Exception.Message)" -Encoding UTF8; Start-Sleep 8 }
  Start-Sleep -Milliseconds 700
}
