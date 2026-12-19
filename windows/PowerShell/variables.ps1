# Ortam degiskenleri -- Linux'taki config/zsh/variables.zsh'nin karsiligi.
#
# Hepsi OTURUM duzeyinde (yalnizca bu kabuk ve altindaki surecler). Kalici
# kullanici degiskeni (HKCU\Environment) bilerek kullanilmiyor:
#   - scoop bazi degiskenleri her guncellemede YENIDEN yaziyor. Ornek: bat
#     manifesti `env_set: BAT_CONFIG_DIR=$dir` tasiyor; kalici deger `scoop
#     update bat` ile sessizce scoop klasorune geri donerdi. Burada her
#     oturumda ustune yaziliyor.
#   - Bu araclarin hepsi terminalden aciliyor; disaridan (Explorer) acilan
#     bir surecin bu degerleri gormesine ihtiyac yok.
#
# $DOTFILES profile.ps1'de tanimli. Mutlak ev dizini yolu gomulmez (README).

$env:EDITOR = 'nvim'

$env:STARSHIP_CONFIG = "$DOTFILES\windows\starship.toml"

# --- Linux ile ortak yapilandirmalar: depodaki config/ klasoru, YALNIZCA OKUNUR ---
# (Windows'tan config/ altina yazilmaz; bkz. windows/README.md)
$env:BAT_CONFIG_DIR  = "$DOTFILES\config\bat"
$env:BAT_CONFIG_PATH = "$DOTFILES\config\bat\config"
$env:EZA_CONFIG_DIR  = "$DOTFILES\config\eza"
$env:LG_CONFIG_FILE  = "$DOTFILES\config\lazygit\config.yml"

# --- yazi ---
# yazi dosya turu tespiti icin `file` ister; Windows'ta yok, Git for Windows'unki kullanilir.
# Yazi yapilandirmasi (config/yazi) PAYLASILMIYOR: sshfs/mount eklentileri ve
# acicilar Linux'a ozgu. Windows varsayilanlariyla calisir.
if ($env:GIT_INSTALL_ROOT -and (Test-Path "$env:GIT_INSTALL_ROOT\usr\bin\file.exe")) {
    $env:YAZI_FILE_ONE = "$env:GIT_INSTALL_ROOT\usr\bin\file.exe"
}
