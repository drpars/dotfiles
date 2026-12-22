# windows/

Windows 11 (PowerShell 7 + Windows Terminal) yapılandırması. Linux tarafının
mantığını izler — depo `~\.dotfiles`, tek kaynak — ama **yalnızca bu klasörde
yaşar**.

## Sınır kuralı

Windows'tan bu depoda **yalnızca `windows/` değişir**. `config/`, `home/`, kök
`README.md`, `.githooks/` gibi Linux'u ilgilendiren her şey Arch'tan yönetilir.
Windows yalnızca `config/` altındaki ortak ayarları **okur** (bat, eza, lazygit,
yazi eklentileri ve teması).

Kural bir kancayla korunur: Windows klonunda `core.hooksPath = windows/hooks`
(`install.ps1` ayarlar). `windows/hooks/pre-commit` önce depodaki gitleaks
kancasını (`.githooks/pre-commit`) çalıştırır, sonra `windows/` dışında bir yol
staged ise commit'i durdurur. Arch klonunu etkilemez (orada `core.hooksPath =
.githooks`).

## Parçalar

| Parça | Nasıl |
|---|---|
| PowerShell profili | `PowerShell/` — `profile.ps1` + `variables`/`colors`/`functions`/`alias` (zsh düzeninin karşılığı). `Documents\PowerShell\…_profile.ps1` yalnızca onu dot-source eden tek satır. Yalnızca pwsh 7 |
| Prompt | `starship.toml` — eski `config/spaceship.zsh` düzeni (`STARSHIP_CONFIG`) |
| bat, eza, lazygit | Depodaki `config/` salt-okunur kullanılır (oturum değişkenleri, `variables.ps1`) |
| yazi | Ayar dosyaları `yazi/` altında, Windows'a özel (`YAZI_CONFIG_HOME`). `plugins` ve `flavors`, `config/yazi/` altındakilere junction; sürümleri Arch belirler. **`ya pkg` Windows'ta çalıştırılmaz**, junction'dan `config/`'e yazar |
| git | `~\.gitconfig` yalnızca `home/.gitconfig`'i `[include]` eder; makineye özel ayar (kimlik bilgisi yardımcısı) `~\.gitconfig.local` |
| Paketler | `packages/scoopfile.json` (scoop: CLI araçları, Nerd Font'lar), `packages/winget.json` (pwsh 7) |
| Windows Terminal | `terminal/settings.json` **kopyalanır** (WT dosyayı yeniden yazdığı için symlink tutmuyor); arayüzden değişiklik `save.ps1` ile geri yazılır. Tokyo Night = kitty'deki palet |

Symlink kullanılmaz: Windows'ta Developer Mode ya da yönetici ister, OneDrive
yönlendirmesinde kırılır. Klasörler için junction bu izinleri istemez; yazi onu
kullanır.

## Kurulum

Temiz makinede:

```powershell
irm get.scoop.sh | iex; scoop install git
git clone https://github.com/drpars/dotfiles.git ~\.dotfiles
~\.dotfiles\windows\install.ps1
```

`install.ps1 -Check` hiçbir şeye dokunmadan ayrışmayı raporlar.

## Bilinen tuzaklar (ölçüldü)

- **Font adı:** Nerd Fonts v3'ün Windows'taki aile adı `JetBrainsMono NF`;
  Linux/kitty'deki "JetBrainsMono Nerd Font" adı WT'de bulunamaz.
- **scoop fontu oturuma tanıtmıyor:** dosyayı kopyalayıp HKCU'ya kaydediyor,
  ama font bir sonraki oturum açılışına kadar hiçbir uygulamada yok.
  `install.ps1` bunu `AddFontResource` + `WM_FONTCHANGE` ile hemen çözer.
- **`BAT_CONFIG_DIR`:** scoop'un bat manifesti her güncellemede kalıcı değeri
  kendi klasörüne yazıyor; bu yüzden değişkenler kalıcı değil, oturum düzeyinde.
- **eza ve stdin:** stdin terminal değilse eza dosya adlarını stdin'den okur;
  yönlendirilmiş testte argümansız `ls` boş çıkar, gerçek terminalde sorun yok.

## Linux için öneriler (uygulanmadı)

Windows'tan Linux tarafına dokunulmaz; bunlar Arch'ta istenirse yapılır.

- **Ortak prompt:** `starship.toml` zsh ile de çalışır. `config/starship.toml`
  yapılıp `.zshrc`'de `zinit light spaceship-prompt/spaceship-prompt` yerine
  `eval "$(starship init zsh)"` yazılırsa iki sistem tek dosyayı paylaşır
  (`pacman -S starship`; `config/spaceship.zsh` ve `~/.config` bağı kalkar).
  O zaman Windows'taki `STARSHIP_CONFIG` de `config/`'i gösterir.
- **Kök README:** `windows/` satırı bu dosyaya bağlanabilir.
- **`config/qt6ct/qt6ct.conf`:** `color_scheme_path` mutlak `/home/drpars/…` yolu
  taşıyor (README'nin "mutlak yol gömülmez" kuralı; qt6ct arayüzü geri yazıyor).
