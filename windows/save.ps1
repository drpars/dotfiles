# Geri yon: Windows Terminal'in canli settings.json'unu depoya yazar
# (claude/save.sh'in karsiligi). Ayarlar arayuzden degistirildiginde kullanilir.
# Commit ETMEZ; farki gosterir, karari kullaniciya birakir.
#
#   .\save.ps1

$ErrorActionPreference = 'Stop'
$Repo  = Split-Path -Parent $PSScriptRoot
$Canli = "$env:LOCALAPPDATA\Packages\Microsoft.WindowsTerminal_8wekyb3d8bbwe\LocalState\settings.json"
$Depo  = "$PSScriptRoot\terminal\settings.json"

if (-not (Test-Path $Canli)) { Write-Error "Windows Terminal ayari bulunamadi: $Canli" }

$Icerik = [IO.File]::ReadAllText($Canli) -replace "`r`n", "`n"
if ((Test-Path $Depo) -and ([IO.File]::ReadAllText($Depo) -eq $Icerik)) {
    Write-Host 'Degisiklik yok: depodaki settings.json canli ayarla ayni.' -ForegroundColor Green
    exit 0
}
[IO.File]::WriteAllText($Depo, $Icerik, (New-Object System.Text.UTF8Encoding($false)))
Write-Host "Yazildi: windows/terminal/settings.json" -ForegroundColor Cyan
git -C $Repo --no-pager diff --stat -- windows/terminal/settings.json
Write-Host 'Gozden gecir: git diff windows/terminal/settings.json' -ForegroundColor DarkGray
