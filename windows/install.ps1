# Windows kurulumu -- eski Install-Tools.ps1'in yerine.
#
#   .\install.ps1          kurar / yerlestirir (yonetici GEREKMEZ)
#   .\install.ps1 -Check   hicbir sey degistirmeden ayrismayi raporlar
#
# Geri yon (Windows Terminal ayarini depoya geri yazmak): .\save.ps1
#
# Depo ~\.dotfiles altinda olmali (Linux'taki gibi). Temiz makinede once:
#   irm get.scoop.sh | iex ; scoop install git
#   git clone https://github.com/drpars/dotfiles.git ~\.dotfiles
#
# Ne yerlestirilir:
#   - scoop paketleri  <- packages/scoopfile.json  (scoop import)
#   - winget paketleri <- packages/winget.json     (winget import; pwsh 7)
#   - Documents\PowerShell\Microsoft.PowerShell_profile.ps1 : depodaki
#     PowerShell/profile.ps1'i dot-source eden TEK SATIR (symlink degil)
#   - ~\.gitconfig : depodaki home/.gitconfig'i [include] eden yonlendirme
#   - windows/yazi/plugins ve flavors : config/yazi altindakilere junction
#     (yonetici istemez; depoda yok sayilir)
#   - Windows Terminal settings.json <- terminal/settings.json (KOPYA)
#     WT dosyayi kaydederken yeniden yazdigi icin symlink tutmuyor; kopya +
#     -Check ile ayrisma denetimi + save.ps1 ile geri yazma.
# Var olan ve farkli olan her hedef once <ad>.yedek_<zaman> olarak saklanir.
#
# Windows PowerShell 5.1'de de calisir (temiz makinede pwsh 7 henuz yok).

[CmdletBinding()]
param([switch]$Check)

$ErrorActionPreference = 'Stop'
$Repo = Split-Path -Parent $PSScriptRoot          # ~\.dotfiles
$Win  = $PSScriptRoot                             # ~\.dotfiles\windows
$Enc  = New-Object System.Text.UTF8Encoding($false)
$Ts   = Get-Date -Format 'yyyyMMdd-HHmmss'

$ProfileStub = "$([Environment]::GetFolderPath('MyDocuments'))\PowerShell\Microsoft.PowerShell_profile.ps1"
$GitStub     = "$HOME\.gitconfig"
$WtSettings  = "$env:LOCALAPPDATA\Packages\Microsoft.WindowsTerminal_8wekyb3d8bbwe\LocalState\settings.json"

# Yonlendirme dosyalarinin icerigi. Mutlak ev dizini yolu gomulmez: $HOME ve ~
# calisma aninda genisler.
$ProfileText = "# ~\.dotfiles\windows\PowerShell\profile.ps1'e yonlendirme. Burayi duzenleme; depodaki dosyayi duzenle.`n" +
               ". `"`$HOME\.dotfiles\windows\PowerShell\profile.ps1`"`n"
$GitText     = "# ~/.dotfiles/home/.gitconfig'e yonlendirme (Linux'ta ~/.gitconfig symlink). Burayi duzenleme.`n" +
               "[include]`n`tpath = ~/.dotfiles/home/.gitconfig`n"

$script:Drift = 0
function Write-Durum([string]$Ad, [string]$Durum, [string]$Renk = 'Gray') {
    Write-Host ('  {0,-28} ' -f $Ad) -NoNewline
    Write-Host $Durum -ForegroundColor $Renk
}

# Hedef dosyayi istenen icerige getirir (ya da -Check'te yalnizca karsilastirir).
function Sync-File([string]$Ad, [string]$Hedef, [string]$Icerik, [string]$Kaynak) {
    if ($Kaynak) { $Icerik = [IO.File]::ReadAllText($Kaynak) }
    $Var = Test-Path $Hedef
    # Satir sonu farki ayrisma sayilmaz (WT kaydederken CRLF yazabiliyor).
    $Ayni = $Var -and (([IO.File]::ReadAllText($Hedef) -replace "`r`n", "`n") -eq ($Icerik -replace "`r`n", "`n"))
    if ($Ayni) { Write-Durum $Ad 'ayni' 'Green'; return }
    $script:Drift++
    if ($Check) { Write-Durum $Ad $(if ($Var) { 'FARKLI' } else { 'YOK' }) 'Yellow'; return }
    if ($Var) {
        Copy-Item $Hedef "$Hedef.yedek_$Ts"
        Write-Durum $Ad "guncellendi (eski: $(Split-Path -Leaf $Hedef).yedek_$Ts)" 'Cyan'
    } else {
        New-Item -ItemType Directory -Force (Split-Path $Hedef) | Out-Null
        Write-Durum $Ad 'olusturuldu' 'Cyan'
    }
    [IO.File]::WriteAllText($Hedef, $Icerik, $Enc)
}

# Klasor baglantisi (junction): symlink'in aksine yonetici/Developer Mode istemez.
# Yerinde gercek bir klasor varsa dokunulmaz, yalnizca bildirilir.
function Sync-Junction([string]$Ad, [string]$Yol, [string]$Hedef) {
    $Oge = Get-Item -LiteralPath $Yol -Force -ErrorAction SilentlyContinue
    if ($Oge -and $Oge.LinkType -eq 'Junction' -and @($Oge.Target)[0] -eq $Hedef) { Write-Durum $Ad 'ayni' 'Green'; return }
    $script:Drift++
    if ($Oge -and $Oge.LinkType -ne 'Junction') { Write-Durum $Ad 'junction DEGIL, elle bakilmali' 'Yellow'; return }
    if ($Check) { Write-Durum $Ad $(if ($Oge) { 'FARKLI' } else { 'YOK' }) 'Yellow'; return }
    if ($Oge) { [IO.Directory]::Delete($Yol) }   # yalnizca baglantiyi siler, hedefi degil
    New-Item -ItemType Junction -Path $Yol -Value $Hedef | Out-Null
    Write-Durum $Ad 'baglandi' 'Cyan'
}

Write-Host "$(if ($Check) { 'Denetim' } else { 'Kurulum' }): $Repo" -ForegroundColor Magenta

# --- 1. Paketler ---
Write-Host '1. Paketler' -ForegroundColor Yellow
if (-not (Get-Command scoop -ErrorAction SilentlyContinue)) {
    if ($Check) { Write-Durum 'scoop' 'KURULU DEGIL' 'Yellow'; $script:Drift++ }
    else { Invoke-RestMethod -Uri https://get.scoop.sh | Invoke-Expression }
}
if (Get-Command scoop -ErrorAction SilentlyContinue) {
    $Liste = Get-Content "$Win\packages\scoopfile.json" -Raw | ConvertFrom-Json
    $Kurulu = @(scoop export | Out-String | ConvertFrom-Json).apps.Name
    $Eksik = @($Liste.apps.Name | Where-Object { $_ -notin $Kurulu })
    $Fazla = @($Kurulu | Where-Object { $_ -notin $Liste.apps.Name })
    if ($Eksik.Count -eq 0) { Write-Durum 'scoop paketleri' 'tam' 'Green' }
    else {
        $script:Drift++
        Write-Durum 'scoop paketleri' "eksik: $($Eksik -join ', ')" 'Yellow'
        if (-not $Check) { scoop import "$Win\packages\scoopfile.json" }
    }
    if ($Fazla.Count) { Write-Durum 'listede olmayan' "$($Fazla -join ', ') (scoopfile.json'a eklenmeli mi?)" 'DarkYellow' }
}
# scoop'un nerd-fonts manifestleri dosyayi kopyalayip HKCU'ya kaydediyor. Iki tuzak:
#   - Kayit eksik kalabiliyor (olculdu 2026-12-19: 41 dosya yerinde, kayit 0). O zaman
#     font yeniden baslatinca kayboluyor. Kalicilik yalnizca bu kayitta, o yuzden
#     burada denetlenip onariliyor.
#   - Acik oturuma TANITILMIYOR: kayit olsa da font bir sonraki oturum acilisina kadar
#     hicbir uygulamada yok (WT "Unable to find ... font"). AddFontResource +
#     WM_FONTCHANGE hemen etkinlestiriyor; bu tek basina kalici degil.
# Windows'taki aile adi "JetBrainsMono NF".
$FontReg  = 'HKCU:\SOFTWARE\Microsoft\Windows NT\CurrentVersion\Fonts'
$Fontlar  = @(Get-ChildItem "$env:LOCALAPPDATA\Microsoft\Windows\Fonts" -Filter '*NerdFont*.ttf' -ErrorAction SilentlyContinue)
$Kayit    = Get-Item $FontReg -ErrorAction SilentlyContinue
$Kayitsiz = @($Fontlar | Where-Object { -not $Kayit -or $Kayit.GetValue("$($_.BaseName) (TrueType)") -ne $_.FullName })
if ($Fontlar.Count -eq 0) { $script:Drift++; Write-Durum 'Nerd Font dosyalari' 'YOK' 'Yellow' }
elseif ($Kayitsiz.Count -eq 0) { Write-Durum 'Nerd Font kaydi' "tam ($($Fontlar.Count))" 'Green' }
else {
    $script:Drift++
    if ($Check) { Write-Durum 'Nerd Font kaydi' "EKSIK: $($Kayitsiz.Count)/$($Fontlar.Count) (yeniden baslatinca kaybolur)" 'Yellow' }
    else {
        if (-not $Kayit) { New-Item $FontReg -Force | Out-Null }
        foreach ($F in $Kayitsiz) { New-ItemProperty $FontReg -Name "$($F.BaseName) (TrueType)" -Value $F.FullName -PropertyType String -Force | Out-Null }
        Write-Durum 'Nerd Font kaydi' "$($Kayitsiz.Count) kayit eklendi" 'Cyan'
    }
}
if (-not $Check -and $Fontlar.Count) {
    Add-Type -Namespace Win -Name Font -ErrorAction SilentlyContinue -MemberDefinition @"
[DllImport("gdi32.dll", CharSet = CharSet.Unicode)] public static extern int AddFontResourceW(string file);
[DllImport("user32.dll", CharSet = CharSet.Unicode)] public static extern IntPtr SendMessageTimeoutW(IntPtr hWnd, uint msg, UIntPtr w, IntPtr l, uint flags, uint timeout, out UIntPtr result);
"@
    foreach ($F in $Fontlar) { [void][Win.Font]::AddFontResourceW($F.FullName) }
    $Sonuc = [UIntPtr]::Zero
    [void][Win.Font]::SendMessageTimeoutW([IntPtr]0xffff, 0x001D, [UIntPtr]::Zero, [IntPtr]::Zero, 2, 3000, [ref]$Sonuc)
    Write-Durum 'Nerd Font oturuma' "$($Fontlar.Count) dosya etkin" 'Green'
}

$Ids = (Get-Content "$Win\packages\winget.json" -Raw | ConvertFrom-Json).Sources.Packages.PackageIdentifier
foreach ($Id in $Ids) {
    $Var = winget list --id $Id --exact --accept-source-agreements 2>$null | Select-String -SimpleMatch $Id
    if ($Var) { Write-Durum "winget $Id" 'kurulu' 'Green' }
    else {
        $script:Drift++
        Write-Durum "winget $Id" 'KURULU DEGIL' 'Yellow'
        if (-not $Check) { winget install --id $Id --exact --source winget --accept-package-agreements --accept-source-agreements --disable-interactivity }
    }
}

# --- 2. Yonlendirme dosyalari ---
Write-Host '2. Yonlendirmeler' -ForegroundColor Yellow
Sync-File 'pwsh profili' $ProfileStub $ProfileText
Sync-File '~\.gitconfig' $GitStub $GitText
foreach ($K in 'plugins', 'flavors') { Sync-Junction "yazi $K" "$Win\yazi\$K" "$Repo\config\yazi\$K" }

# --- 3. Windows Terminal ---
Write-Host '3. Windows Terminal' -ForegroundColor Yellow
if (Test-Path (Split-Path $WtSettings)) { Sync-File 'settings.json' $WtSettings $null "$Win\terminal\settings.json" }
else { Write-Durum 'settings.json' 'Windows Terminal kurulu degil' 'DarkYellow' }

# --- 4. Depo ayarlari (klonlanmaz, klon basina bir kez) ---
Write-Host '4. Depo ayarlari' -ForegroundColor Yellow
# hooksPath: windows/hooks/pre-commit gitleaks'i calistirir VE windows/ disina
# yazmayi engeller (sinir kurali, windows/README.md).
foreach ($Ayar in @(@('core.hooksPath', 'windows/hooks'), @('core.autocrlf', 'false'))) {
    $Simdi = git -C $Repo config --local --get $Ayar[0]
    if ($Simdi -eq $Ayar[1]) { Write-Durum $Ayar[0] $Ayar[1] 'Green' }
    else {
        $script:Drift++
        if ($Check) { Write-Durum $Ayar[0] "FARKLI (simdi: '$Simdi', olmali: '$($Ayar[1])')" 'Yellow' }
        else { git -C $Repo config --local $Ayar[0] $Ayar[1]; Write-Durum $Ayar[0] "$($Ayar[1]) yapildi" 'Cyan' }
    }
}

if ($Check) {
    if ($script:Drift) { Write-Host "`n$script:Drift ayrisma. Uygulamak icin: .\install.ps1  (WT'deki degisikligi depoya almak icin: .\save.ps1)" -ForegroundColor Yellow; exit 1 }
    Write-Host "`nAyrisma yok." -ForegroundColor Green
} else {
    Write-Host "`nBitti. Yeni bir terminal sekmesi acin." -ForegroundColor Magenta
}
