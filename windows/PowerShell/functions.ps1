# Fonksiyonlar -- Linux'taki config/zsh/functions.zsh'nin karsiligi.
# Windows'ta karsiligi olmayanlar (claude sarmalayicisi, yazi eklenti
# denetimi) yok.

# yazi: cikista yazi'nin son dizinine gec (yazi belgesindeki PowerShell sarmalayicisi).
function y {
    $tmp = (New-TemporaryFile).FullName
    yazi @args --cwd-file="$tmp"
    $cwd = Get-Content -Path $tmp -Encoding UTF8
    if (-not [string]::IsNullOrEmpty($cwd) -and $cwd -ne $PWD.Path) {
        Set-Location -LiteralPath (Resolve-Path -LiteralPath $cwd).Path
    }
    Remove-Item -Path $tmp
}

# ~\.ssh altindaki tum ozel anahtarlari agent'a yukler (Linux'taki sshkeys'in karsiligi).
#
# Once agent'taki parmak izleri okunur, eslesenler atlanir: tekrar cagirmak
# bedava, yalnizca eksik olanin parolasi sorulur. Anahtar listesi gomulmez:
# .pub'i olan her ozel anahtar aday.
#
# Windows OpenSSH tam yoluyla cagrilir: scoop git'in getirdigi ssh-add PATH'te
# once bulunabiliyor ve o, Windows ssh-agent servisini gormuyor.
function sshkeys {
    $ssh = "$env:SystemRoot\System32\OpenSSH"
    $ok = $PSStyle.Bold + $PSStyle.Foreground.FromRgb(0x9ece6a)
    $warn = $PSStyle.Bold + $PSStyle.Foreground.FromRgb(0xe0af68)
    $dim = $PSStyle.Foreground.FromRgb(0x565f89)
    $r = $PSStyle.Reset

    # ssh-add -l: 0 = anahtar var, 1 = agent bos, 2 = agent'a ulasilamiyor.
    $listing = & "$ssh\ssh-add.exe" -l 2>$null
    if ($LASTEXITCODE -eq 2) {
        Write-Host "${warn}ssh-agent'a ulasilamiyor$r ${dim}(servis: Get-Service ssh-agent)$r"
        return
    }
    $loaded = @($listing | ForEach-Object { ($_ -split ' ')[1] })

    $added = @(); $failed = @(); $skipped = 0
    foreach ($pub in Get-ChildItem "$HOME\.ssh\*.pub" -ErrorAction SilentlyContinue) {
        $key = $pub.FullName -replace '\.pub$', ''
        if (-not (Test-Path $key)) { continue }
        $fp = ((& "$ssh\ssh-keygen.exe" -lf $pub.FullName 2>$null) -split ' ')[1]
        if ($fp -and $loaded -contains $fp) { $skipped++; continue }
        & "$ssh\ssh-add.exe" $key
        if ($LASTEXITCODE -eq 0) { $added += (Split-Path -Leaf $key) } else { $failed += (Split-Path -Leaf $key) }
    }

    if ($added.Count) { Write-Host "$ok==> Eklendi:$r $($added -join ', ')" }
    if ($skipped) { Write-Host "$dim    Zaten yuklu: $skipped anahtar$r" }
    if ($failed.Count) { Write-Host "$warn==> Eklenemedi:$r $($failed -join ', ')"; return }
    if (-not $added.Count -and -not $skipped) { Write-Host "$warn~\.ssh altinda .pub'i olan ozel anahtar bulunamadi$r" }
}

# Tam guncelleme: scoop'taki her sey + winget.json'daki paketler.
# `update` yalnizca scoop'a bakar (Linux'ta `update` = resmi depolar).
# winget tarafi BILEREK `winget upgrade --all` degil: o, winget'in tanidigi
# her programi (kendi kurmadiklari dahil) yukseltir. Burada yalnizca depodaki
# listede olanlar yukseltilir.
function full-update {
    $h = $PSStyle.Bold + $PSStyle.Foreground.FromRgb(0x7aa2f7)
    $ok = $PSStyle.Bold + $PSStyle.Foreground.FromRgb(0x9ece6a)
    $warn = $PSStyle.Bold + $PSStyle.Foreground.FromRgb(0xe0af68)
    $dim = $PSStyle.Foreground.FromRgb(0x565f89)
    $r = $PSStyle.Reset
    $sw = [Diagnostics.Stopwatch]::StartNew()

    Write-Host "$h==> Tam guncelleme$r ${dim}scoop + winget.json$r"
    scoop update
    scoop update *
    if (-not $?) { Write-Host "$warn==> scoop yukseltmesi yarim kaldi.$r"; return }

    $list = "$DOTFILES\windows\packages\winget.json"
    $ids = (Get-Content $list -Raw | ConvertFrom-Json).Sources.Packages.PackageIdentifier
    foreach ($id in $ids) {
        Write-Host "$h==> winget$r $id"
        winget upgrade --id $id --exact --source winget --accept-package-agreements --disable-interactivity
    }

    $t = $sw.Elapsed
    $sure = if ($t.TotalSeconds -ge 60) { '{0} dk {1} sn' -f [int][math]::Floor($t.TotalMinutes), $t.Seconds } else { '{0} sn' -f $t.Seconds }
    Write-Host "$ok==> Bitti$r $dim($sure)$r"
}

# Profil dosyalarini duzenle (eski Windows profilindeki `config`).
function config { nvim "$PSScriptRoot" }

# Komutun yerini goster.
function which {
    param([Parameter(Mandatory)][string]$Name)
    Get-Command $Name -All | ForEach-Object {
        if ($_.CommandType -eq 'Application') { $_.Source } else { "$($_.CommandType): $($_.Definition)" }
    }
}
