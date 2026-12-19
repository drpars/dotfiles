# PowerShell 7 profili -- Linux'taki home/.zshrc'nin karsiligi.
#
# Depo ~\.dotfiles altinda durur. Documents\PowerShell\Microsoft.PowerShell_profile.ps1
# yalnizca bu dosyayi dot-source eden TEK SATIRDIR (windows/install.ps1 yazar).
# Symlink kullanilmiyor: Windows'ta symlink Developer Mode ya da yonetici ister,
# Documents klasoru OneDrive'a yonlendirilmisse de kirilir. Duzenlenecek dosya
# burasidir, Documents altindaki degil.
#
# Yalnizca pwsh 7 hedefleniyor (PSReadLine tahmini, $PSStyle). 5.1'de yuklenmez.

if ($PSVersionTable.PSVersion.Major -lt 7) { return }

$DOTFILES = (Resolve-Path "$PSScriptRoot\..\..").Path

# --- Source/Load (.zshrc'deki sira) ---
. "$PSScriptRoot\variables.ps1"
. "$PSScriptRoot\colors.ps1"
. "$PSScriptRoot\functions.ps1"
. "$PSScriptRoot\alias.ps1"

# --- History (zsh: HISTSIZE/SAVEHIST, hist_ignore_all_dups, hist_ignore_space) ---
Set-PSReadLineOption -MaximumHistoryCount 50000 -HistoryNoDuplicates -HistorySearchCursorMovesToEnd
# Boslukla baslayan komut gecmise yazilmaz (hist_ignore_space).
Set-PSReadLineOption -AddToHistoryHandler {
    param($line)
    -not $line.StartsWith(' ')
}

# --- Oneri (zsh-autosuggestions) ---
# Gecmis + eklenti kaynakli satir ici oneri; saga ok / End kabul eder.
# Cikti yonlendirilmisse (VT yok) PSReadLine bunu sonlandirici hatayla reddeder
# ve profilin GERI KALANI yuklenmez -- olculdu; o yuzden try.
try { Set-PSReadLineOption -PredictionSource HistoryAndPlugin -PredictionViewStyle InlineView } catch { }

# --- Soz dizimi renkleri (fast-syntax-highlighting), TokyoNight ---
$fg = $PSStyle.Foreground
Set-PSReadLineOption -Colors @{
    Command          = $fg.FromRgb(0x7aa2f7)
    Parameter        = $fg.FromRgb(0xe0af68)
    String           = $fg.FromRgb(0x9ece6a)
    Variable         = $fg.FromRgb(0xbb9af7)
    Keyword          = $fg.FromRgb(0xbb9af7)
    Operator         = $fg.FromRgb(0x89ddff)
    Number           = $fg.FromRgb(0xff9e64)
    Type             = $fg.FromRgb(0x2ac3de)
    Member           = $fg.FromRgb(0x7dcfff)
    Comment          = $fg.FromRgb(0x565f89)
    Error            = $fg.FromRgb(0xf7768e)
    InlinePrediction = $fg.FromRgb(0x565f89)
    Selection        = $PSStyle.Background.FromRgb(0x283457)
}
Remove-Variable fg

# --- Tuslar (.zshrc'deki bindkey listesi) ---
# Home/End, Ctrl+Sol/Sag, Ctrl+Backspace, Ctrl+Delete PSReadLine'in Windows
# kipinde zaten ayni ise bagli; yalnizca farkli olanlar burada.
Set-PSReadLineKeyHandler -Key UpArrow   -Function HistorySearchBackward  # history-substring-search-up
Set-PSReadLineKeyHandler -Key DownArrow -Function HistorySearchForward   # history-substring-search-down
Set-PSReadLineKeyHandler -Key Ctrl+j    -Function BackwardKillLine       # imlecten oncesini sil

# --- fzf (fzf-tab + `fzf --zsh` + forgit) ---
# Ctrl+T dosya, Ctrl+R gecmis, Alt+C dizin; Tab fzf ile tamamlama.
# GitKeyBindings: Ctrl+G Ctrl+F/B/H/S... (dosya, dal, commit, stash) -- forgit'in yerine.
if (Get-Module -ListAvailable PSFzf) {
    Import-Module PSFzf
    Set-PsFzfOption -PSReadlineChordProvider 'Ctrl+t' `
                    -PSReadlineChordReverseHistory 'Ctrl+r' `
                    -PSReadlineChordSetLocation 'Alt+c' `
                    -GitKeyBindings -EnableFd
    Set-PSReadLineKeyHandler -Key Tab -ScriptBlock { Invoke-FzfTabCompletion }
}

# --- Imlec: Claude masaustu terminali, Windows Terminal'deki gibi ---
# Yanip sonen ince cubuk (DECSCUSR 5) + TokyoNight imlec rengi (OSC 12).
if ($env:TERM_PROGRAM -eq 'claude-desktop') {
    [Console]::Write("`e[5 q`e]12;#C0CAF5`e\")
}

# --- Prompt (windows/starship.toml, STARSHIP_CONFIG variables.ps1'de) ---
if (Get-Command starship -ErrorAction SilentlyContinue) {
    Invoke-Expression (& starship init powershell --print-full-init | Out-String)
}

# --- zoxide (Linux'taki gibi `cd`'nin yerine; `cdi` fzf ile secer) ---
# zoxide belgesi: profilin EN SONUNDA baslatilmali.
if (Get-Command zoxide -ErrorAction SilentlyContinue) {
    Invoke-Expression (& { (zoxide init --cmd cd powershell | Out-String) })
}
