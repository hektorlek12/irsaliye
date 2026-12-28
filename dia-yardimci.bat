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
Add-Type -AssemblyName System.Windows.Forms, UIAutomationClient, UIAutomationTypes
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

# ---- KURULUM (yalnızca bir kez) ----
if (-not $PSCommandPath) {
  New-Item -ItemType Directory -Force $dir | Out-Null
  Write-Host 'İRSALİYE KONTROL - BARKOD YARDIMCISI KURULUMU' -ForegroundColor Cyan
  $c = @{ mail = Read-Host 'Sitedeki e-posta adresiniz'; sifre = Read-Host 'Site şifreniz' -AsSecureString; dia = Read-Host 'DİA parolanız (boş bırakıp sitede de girebilirsiniz)' -AsSecureString; kilit = '' }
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
  Start-Sleep 2
  Mesaj "Kurulum tamam. Bu bilgisayar sitede '$pc' adıyla görünecek ve Windows her açıldığında kendiliğinden çalışacak."
  return
}

$tek = New-Object Threading.Mutex($false, 'IrsaliyeDiaYardimci'); try { if (-not $tek.WaitOne(3000)) { return } } catch {}
$c = Import-Clixml $cfg

# ---- DİA ----
function Bul($desen) { foreach ($h in [W]::All()) { if ([W]::Title($h) -match $desen) { return $h } }; return $null }
function One($h) { if ([W]::IsIconic($h)) { [void][W]::ShowWindow($h, 9) }
  [W]::keybd_event(0x12,0,0,0); [void][W]::SetForegroundWindow($h); [W]::keybd_event(0x12,0,2,0); Start-Sleep -Milliseconds 400 }
function Tus($k, $kez = 1, $bekle = 250) {
  for ($i = 0; $i -lt $kez; $i++) {
    if ((Baslik) -notmatch 'D[İI]A|SCF2300|ETK1202|RPR4200|Uyar') { throw "DİA önde değil, durduruldu" }
    [System.Windows.Forms.SendKeys]::SendWait($k); Start-Sleep -Milliseconds $bekle
  }
}
function Yapistir($m) { [System.Windows.Forms.Clipboard]::SetText([string]$m); Tus '^v' }
# Kilit penceresi: parola kutusu olan ya da ekran kodu ([SCF2300] gibi) taşımayan DİA penceresi
function Surec($h) { $p = 0; [void][W]::GetWindowThreadProcessId($h, [ref]$p); $p }
function DiaPencere { foreach ($h in [W]::All()) { if ([W]::Title($h) -match 'D[İI]A') {
  if ((Get-Process -Id (Surec $h)).ProcessName -notmatch 'chrome|msedge|firefox|explorer|powershell|notepad') { return $h } } }; return $null }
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
$script:sutun = ''
function Bas($k) {
  if ($k.kod -notmatch '^[A-ZÇĞİÖŞÜ0-9 .\-/]{1,40}$' -or [int]$k.adet -lt 1 -or [int]$k.adet -gt 200) { throw 'Geçersiz komut' }
  $eski = $null; try { $eski = [System.Windows.Forms.Clipboard]::GetText() } catch {}
  KilitAc
  $h = Bul 'SCF2300'
  if ($h) {
    One $h
    if ($script:sutun -and $script:sutun -ne $k.tur) { if ($k.tur -eq 'parca') { Tus '{RIGHT}' } else { Tus '{LEFT}' } }
  } else {
    $d = Bul 'D[İI]A'; if (-not $d) { throw 'DİA açık değil' }
    One $d; Tus '^t' 1 900; Yapistir 'scf2300'; Start-Sleep -Milliseconds 600; Tus '{DOWN}' 3; Tus '{ENTER}' 1 2500
    if (-not (Bul 'SCF2300')) { throw 'Stok listesi açılamadı' }
    if ($k.tur -eq 'parca') { Tus '{RIGHT}' }
  }
  $script:sutun = $k.tur
  Tus '^a'; Yapistir $k.kod; Start-Sleep -Milliseconds 1500
  Tus '{F12}' 1 700; Tus '{LEFT}'; Tus '{ENTER}' 1 1500
  Tus '{DOWN}' 2; Tus '{DOWN}' 3; Yapistir ([string]$k.adet); Tus '{ESC}' 1 600
  Tus '{RIGHT}'; Yapistir '1'; Tus '{ESC}' 1 600
  if ($eski) { [System.Windows.Forms.Clipboard]::SetText($eski) }
  if ($k.deneme) { return "Deneme tamam: $($k.kod), $($k.adet) adet hazır, yazdırılmadı" }
  Tus '{F8}' 1 900; Tus '{F8}' 1 900; Tus '{F3}' 1 900; Tus '{LEFT}'; Tus '{ENTER}' 1 800
  return "$($k.kod), $($k.adet) adet basıldı"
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
      try { $m = if ($k.tur -eq 'sifre') { ParolaKaydet $k.veri } else { Bas $k } } catch { $m = "Basılamadı: $($_.Exception.Message)" }
      Yukle "$($script:uid)/sonuc/$($k.id).json" @{ mesaj = $m }
      Add-Content (Join-Path $dir 'gunluk.txt') "$(Get-Date -Format s) $m" -Encoding UTF8
      $onceki = Get-Date
    }
    $temizle = $false
  } catch { $script:jeton = $null; Add-Content (Join-Path $dir 'gunluk.txt') "$(Get-Date -Format s) HATA $($_.Exception.Message)" -Encoding UTF8; Start-Sleep 8 }
  Start-Sleep 2
}
