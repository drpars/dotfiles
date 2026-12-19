# Kisayollar -- Linux'taki config/zsh/alias.zsh'nin karsiligi. Ayni ad ayni
# isi yapar; Windows'ta karsiligi olmayanlar (pacman, iwctl, waydroid, samba...)
# yok.
#
# PowerShell'de alias argüman almaz: argumanli olanlar kucuk fonksiyondur.
# Komut onceligi Alias > Function, yani golgelenen yerlesik alias once
# kaldirilir (ls -> Get-ChildItem).
Remove-Item Alias:ls -Force -ErrorAction SilentlyContinue

# ==========================================================
# TEMEL KABUK VE GEZINME
# ==========================================================
Set-Alias c Clear-Host
function .. { Set-Location .. }
function ... { Set-Location ~ }

# ==========================================================
# DUZENLEME VE GORUNTULEME
# ==========================================================
Set-Alias v nvim
function ff { fastfetch --config examples/12 @args }

# ==========================================================
# DOSYA VE DIZIN YONETIMI (eza)
# ==========================================================
# Linux'taki ll'deki --octal-permissions Windows'ta anlamsiz, cikarildi.
function ls { eza -a --icons --group-directories-first @args }
function ll { eza -al -h --color=always --icons --group-directories-first @args }
function lt { eza -a --tree --level=1 --icons --group-directories-first @args }

# ==========================================================
# PAKET YONETIMI (pacman/yay -> scoop)
# ==========================================================
function install { scoop install @args }
function remove { scoop uninstall @args }
function search { scoop search @args }
# update: yalnizca scoop. Tam guncelleme (scoop + winget) -> full-update (functions.ps1).
function update { scoop update; scoop update * }
function cleancache { scoop cleanup *; scoop cache rm * }

# ==========================================================
# AG
# ==========================================================
function ssh_clear { Remove-Item "$HOME\.ssh\known_hosts" -ErrorAction SilentlyContinue }

# ==========================================================
# DIGER ARACLAR
# ==========================================================
function gs { git status @args }
Set-Alias lg lazygit
