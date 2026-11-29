# Functions
function y() {
  local tmp="$(mktemp -t "yazi-cwd.XXXXXX")" cwd
	yazi "$@" --cwd-file="$tmp"
	if cwd="$(command cat -- "$tmp")" && [ -n "$cwd" ] && [ "$cwd" != "$PWD" ]; then
		builtin cd -- "$cwd"
	fi
	rm -f -- "$tmp"
	_yazi_pkg_check
}

# Uyari metninin tek sahibi: hem taze olcum hem damgadan yeniden basma buradan
# gecer, yani bicim iki yerde ayri ayri bakim istemiyor.
function _yazi_pkg_behind_msg() {
	print -P -- "%F{#e0af68}yazi eklentileri geride%f: ${(j:, :)@} — %F{#7aa2f7}ya pkg upgrade%f"
}

# Eklentiler geride mi -- OLCUM gunde bir, UYARI her cikista, yazi KAPANDIKTAN
# sonra, SALT-OKUMA.
#
# Neden burasi: gercek tetik yazi'nin PAKET SURUMU, ve seyrek atesliyor.
# Olculdu (pacman.log tek dosya, 2026-07-28 kurulumundan beri, rotasyon yok):
# icinde toplam IKI yazi satiri var -- installed 26.5.6-4 (07-29), upgraded
# 26.8.15-1 (08-22 16:58). Olay ayda bir; `y` gunde defalarca kosuyor, aradaki
# farki gunluk damga kapatiyor. Cagri yazi KAPANDIKTAN sonra, cunku eklenti
# kodu zaten bir sonraki acilista yukleniyor -- acilisi geciktirmesinin karsiligi yok.
#
# Neden `ya pkg upgrade` DEGIL: (a) komut package.toml'u ve eklenti agacini
# YERINDE yeniden yazar, ve ikisi de sürümlenen dosya -- sonraki oturumun
# `git status --short`'u kimsenin dokunmadigi kirli dosyalar gorur; (b) kosan
# eklenti kodunu gozden gecirmeden degistirir. Burada yalnizca SORULUYOR:
# yukseltmeyi kullanici baslatir, diff'i okur, commit eder.
#
# Neden aracin kendisi degil: `ya pkg` alt komutlari add/delete/install/list/
# upgrade -- check ya da dry-run YOK, ve `ya pkg list` yalnizca YEREL rev
# basiyor (olculdu: cagri package.toml'un sha256'sini degistirmiyor, cikti da
# uzak sutunu tasimiyor). Yani "lazim mi" sorusunun aracin icinde cevabi yok;
# dedektor `git ls-remote <depo> HEAD`.
#
# Depo adi kurali olculdu: `use` icinde ":" varsa monorepo (yazi-rs/plugins),
# yoksa depo adinin sonuna ".yazi" gelir (KKV9/compress -> compress.yazi).
# 15 girdi -> 8 benzersiz depo; sekizi de rc=0 ve gercek SHA dondurdu.
#
# TUZAK: `ls-remote --heads` KULLANILMAZ. Tum dallari alfabetik listeler ve
# ilk satir varsayilan dal DEGILDIR; bu okuma bir kez "compress geride"
# dedirtti, degildi. Sorulan sey HEAD.
#
# Maliyet olculdu: 8 depo paralel ~0,7-1,0 s, gunde BIR kez; damga tazeyken
# 7 ms -- ve o ucuz yol artik uyariyi da basiyor (damganin 2. satirindan, agi
# hic acmadan). Ag yoksa sessiz gecer ve damga YAZILMAZ -- ertesi kosu yeniden
# dener.
# Damga ~/.local/state altinda, ~/.config/yazi'da DEGIL: orasi depo, damga
# her gun bir diff satiri olurdu.
function _yazi_pkg_check() {
	local pt="${XDG_CONFIG_HOME:-$HOME/.config}/yazi/package.toml"
	local stamp="${XDG_STATE_HOME:-$HOME/.local/state}/yazi/.pkg-check"
	local today=${(%):-%D{%F}}
	[[ -r $pt ]] || return 0

	# Damga AGI gunde bire indirir, UYARIYI degil: olcumun sonucu damganin
	# 2. satirinda duruyor ve taze damgada oradan yeniden basiliyor -- o yol ag
	# acmaz. Gunluk olan olcumun MALIYETI; hatirlatmanin gunde bir kez gorunmesi
	# onun yan etkisiydi ve istenmiyordu. Kullanici bildirdi (2026-09-04): uyari
	# gunun ilk `y`'sinde bir kez cikiyor, o terminal kapaninca gun boyu bir daha
	# gorunmuyordu -- olculdu, damga o gun 05:25'te yazilmisti.
	#
	# Damga bicimi: 1. satir tarih, 2. satir geride kalan depolar (bosluklu).
	# ESKI TEK SATIRLIK damga uyumlu -- 2. satir yoksa liste bos, yani o gun
	# sessiz kalir ve ertesi olcumde yeni bicime doner.
	local -a behind cached
	[[ -f $stamp ]] && cached=( ${(f)"$(<$stamp)"} )

	# Damga package.toml'dan ESKIYSE cevabi bayattir: `ya pkg upgrade` (ve
	# add/delete/install) dosyayi YERINDE yeniden yazar, yani mtime yukselir ve
	# damganin 2. satirindaki liste artik gecmisi anlatir. Bu satir olmadan
	# yukseltmeden SONRA da gun boyu ayni "geride" uyarisi basiliyor -- kullanici
	# bildirdi (2026-09-04): what-size c1a8cb6 -> 1cb456f yukseltildi, uzak HEAD
	# ayni SHA'ydi (olculdu), uyari yine ciktu; damga 11:31'de, yukseltme
	# 11:36'da. Karsilastirma tek stat, catal yok; zsh 5.9.2'de `-nt` alt-saniye
	# ayirt ediyor (1 ms arayla olculdu) ve damga zaten olcumden ~0,6 s SONRA
	# yaziliyor, yani sira guvenli. Damga hic yoksa `-nt` yanlis doner ama o dal
	# zaten asagidaki taze olcume gidiyor (cached bos).
	if [[ ${cached[1]} == $today && ! $pt -nt $stamp ]]; then
		behind=( ${=cached[2]} )
		(( ${#behind} )) && _yazi_pkg_behind_msg $behind
		return 0
	fi

	local -A want
	local line use rev repo
	while IFS= read -r line; do
		case $line in
			(use\ =\ *) use=${${line#*\"}%\"} ;;
			(rev\ =\ *) rev=${${line#*\"}%\"}
				[[ $use == *:* ]] && repo=${use%%:*} || repo=$use.yazi
				want[$repo]=$rev ;;
		esac
	done < $pt
	(( ${#want} )) || return 0

	local tmp=${$(mktemp -d):-}
	[[ -n $tmp ]] || return 0

	# Is kontrolu KAPATILIYOR, yoksa asagidaki `( ... ) &` her depo icin
	# baslarken `[3] <pid>`, biterken `[3] done ( local out= ; ... )` satiri
	# bastiriyor -- 8 depo = 16 satir, ve hepsi `y`'den CIKISTA dokuluyor.
	# Gorunmesi gereken tek satir asagidaki "eklentiler geride" uyarisi.
	# `localoptions` ayari fonksiyon donunce geri aliyor.
	#
	# Olculdu (2026-09-04, pty altinda: `script -qec "zsh -f -i <betik>"
	# /dev/null` -- monitor yalnizca terminal varken aciliyor, tty'siz kabukta
	# iki kol da sessiz gorunur ve olcum anlamsizlasir): monitor acik kolda
	# 3 is icin 6 satir gurultu, nomonitor'lu kolda 0. `wait` ve sonuc
	# toplama etkilenmiyor (8/8 dosya okundu), paralellik duruyor (8 x 0,2 s
	# uyku toplam 0,211 s).
	setopt localoptions nomonitor

	for repo in ${(k)want}; do
		( local out=$(GIT_TERMINAL_PROMPT=0 git ls-remote "https://github.com/$repo" HEAD 2>/dev/null)
		  print -r -- "$repo ${out[1,7]}" > $tmp/${repo//\//_} ) &
	done
	wait

	local answered=0 f h
	for f in $tmp/*(N); do
		read -r repo h < $f
		[[ -n $h ]] || continue
		(( answered++ ))
		[[ $h == ${want[$repo]} ]] || behind+=( ${repo%.yazi} )
	done
	rm -rf $tmp

	# Damga ancak TAM cevapta yazilir. Eksik cevapta yazilan damga, sorulamamis
	# depolari da "guncel" diye kaydeder ve gun boyu oyle basar -- olculdu
	# (2026-09-04, (100)): `package.toml`'a var olmayan bir depo konunca uyari
	# yalnizca oburunu saydi, damga YINE yazildi, hata yok, rc=0. Yani olumsuz
	# cevap ("geride bir sey yok") kapsamini kaybediyordu.
	#
	# ESKI kosul `(( answered ))` idi: EN AZ BIRI cevapladiysa yaziyordu, oysa
	# yorumun kendi niyeti hepsiydi. Yeni kosul maliyet sinifini DEGISTIRMIYOR
	# -- ag tumden yokken zaten damga yazilmiyor ve olcum her cikista yeniden
	# deneniyordu; bu yalnizca ayni davranisi KISMI cevaba da uzatiyor.
	# Cevapsiz bir depo turu YAVASLATMIYOR (olculdu 2026-09-04, bu makine):
	# 8 gercek + 1 var olmayan depo -> 592/665/587 ms, yalniz 8 gercek depo ->
	# 578/605 ms; bacak paralel ve cozunmeyen depo hemen donuyor. Kapsam:
	# ag CALISIRKEN. Ag tumden kopukken olculmedi -- orada `wait` en yavas
	# baglantiyi bekler, ve o davranis bu degisiklikten ONCE de aynidir.
	#
	# Bilinen geride'ler yine BASILIR: "X geride" eksik cevaptan etkilenmiyor,
	# kaybolan sey yalnizca "baska bir sey geride degil" hukmu.
	if (( answered == ${#want} )); then
		mkdir -p ${stamp:h} && { print -r -- $today; print -r -- "$behind"; } > $stamp
	fi

	(( ${#behind} )) && _yazi_pkg_behind_msg $behind
	return 0
}

# ~/.ssh altindaki tum ozel anahtarlari agent'a yukler.
#
# Neden fonksiyon: duz `ssh-add ~/.ssh/*` her cagrida ZATEN YUKLU anahtarlarin
# passphrase'ini de yeniden sorar. Burada once agent'taki parmak izleri
# okunuyor, eslesenler atlaniyor -- tekrar cagirmak bedava, yalnizca eksik
# olan sorulur.
#
# Anahtar listesi makineye gomulmuyor: .pub'i olan her ozel anahtar aday.
# Boylece anahtar adlari makineden makineye degisse de calisir ve yeni anahtar
# eklendiginde burasi guncellenmez.
#
# Ne zaman gerekir: agent bosaldiginda (kullanici oturumu yenilenince oluyor)
# git commit imzalari ve uzak baglantilar passphrase istemeye baslar.
function sshkeys() {
	local h ok warn dim r
	if [[ -t 1 ]]; then
		h=$'%B%F{#7aa2f7}'
		ok=$'%B%F{#9ece6a}'
		warn=$'%B%F{#e0af68}'
		dim=$'%F{#565f89}'
		r=$'%b%f'
	fi

	# ssh-add -l: 0 = anahtar var, 1 = agent bos, 2 = agent'a ulasilamiyor.
	# Ucuncusu bambaska bir ariza, "bos" ile karistirilmamali.
	local listing
	listing=$(ssh-add -l 2>/dev/null)
	if (( $? == 2 )); then
		print -P "${warn}ssh-agent'a ulasilamiyor${r} ${dim}(SSH_AUTH_SOCK bos ya da olu soket)${r}"
		return 2
	fi

	local -a loaded
	loaded=(${(f)"$(print -r -- $listing | awk '{print $2}')"})

	local -a added failed
	local -i skipped=0
	local pub key fp
	# (N): eslesme yoksa desen literal olarak kalmasin.
	for pub in ~/.ssh/*.pub(N); do
		key=${pub%.pub}
		[[ -f $key ]] || continue

		fp=$(ssh-keygen -lf "$pub" 2>/dev/null | awk '{print $2}')
		if [[ -n $fp ]] && (( ${loaded[(I)$fp]} )); then
			(( skipped++ ))
			continue
		fi

		if ssh-add "$key"; then
			added+=(${key:t})
		else
			failed+=(${key:t})
		fi
	done

	(( $#added )) && print -P "${ok}==> Eklendi:${r} ${(j:, :)added}"
	(( skipped )) && print -P "${dim}    Zaten yuklu: ${skipped} anahtar${r}"

	if (( $#failed )); then
		print -P "${warn}==> Eklenemedi:${r} ${(j:, :)failed}"
		return 1
	fi
	if (( $#added == 0 && skipped == 0 )); then
		print -P "${warn}~/.ssh altinda .pub'i olan ozel anahtar bulunamadi${r}"
		return 1
	fi
	return 0
}

# Tam guncelleme: resmi depolar + AUR + VCS paketlerinin yeniden derlenmesi.
# `update` (sudo pacman -Syu) AUR'a dokunmadigi icin kismi yukseltme penceresi
# aciliyor; bir kutuphanenin soname'i degisince AUR paketleri yeniden derlenene
# kadar bozuk kalabilir. Bu fonksiyonun isi o pencereyi kapatmak.
#
# Yukseltme basarisiz olursa orada durur -- .pacnew raporu yarim kalmis bir
# guncellemenin uzerine yaniltici bilgi vermesin.
#
# Renkler colors.zsh'teki TokyoNight fzf degerleriyle ayni. Cikti terminale
# gitmiyorsa (`full-update > log`) degiskenler bos kalir ve kod uretilmez.
# <yol>.pacnew icin: mevcut <yol>'da olup .pacnew'de OLMAYAN etkin satirlar,
# mevcut dosyadaki sirasiyla. Yorum (#, ;) ve bos satir sayilmaz; bosluklar
# normalize edilir (girinti farki sahte fark uretmesin). Cikis: 0, ya da iki
# dosyadan biri okunamiyorsa 2 -- bos cikti "yerel satir yok" demek OLMASIN.
function _pacnew_local_lines() {
	local new=$1 cur=${1%.pacnew}
	[[ -r $cur && -r $new ]] || return 2
	awk '
		{ gsub(/[[:space:]]+/, " "); sub(/^ /, ""); sub(/ $/, "") }
		$0 == "" || /^[#;]/ { next }
		NR == FNR { seen[$0] = 1; next }
		!($0 in seen) { print }
	' $new $cur
}

function full-update() {
	# %B once, %F sonra: ters sirada zsh rengi iki kez yaziyor.
	local h ok warn dim cmd r
	if [[ -t 1 ]]; then
		h=$'%B%F{#7aa2f7}'      # bolum basligi
		ok=$'%B%F{#9ece6a}'     # basari
		warn=$'%B%F{#e0af68}'   # dikkat gerektiren
		dim=$'%F{#565f89}'      # ikincil bilgi
		cmd=$'%F{#2ac3de}'      # kopyalanacak komut
		r=$'%b%f'
	fi

	local -i start=$SECONDS
	print -P "${h}==> Tam guncelleme${r} ${dim}resmi depolar + AUR + VCS yeniden derleme${r}"

	yay -Syu --devel "$@" || {
		local -i rc=$?
		print -P "${warn}==> Yukseltme yarim kaldi (cikis $rc); .pacnew denetimi atlandi.${r}"
		return $rc
	}

	# Birlestirilmemis .pacnew/.pacsave dosyalari sessizce birikir ve aylar
	# sonra "guncellemeden sonra bozuldu" olarak geri doner. Yalnizca listele:
	# hicbir sey kendiliginden birlestirilmez.
	local -a diffs
	diffs=(${(f)"$(pacdiff -o 2>/dev/null)"})
	if (( $#diffs )); then
		print -P "${warn}==> Yapilandirma: elle bakilmasi gereken ${#diffs} dosya${r}"
		# Dosya adlari `print -P` ile basilmaz: icindeki % isareti bicim
		# dizisi sanilir.
		local f line
		local -a lost
		for f in $diffs; do
			print -r -- "      $f"
			[[ $f == *.pacnew ]] || continue
			# Birlestirmede "ustune yaz" yerel satirlari uyarisiz dusurur:
			# qemu.conf'un user/group/cgroup_device_acl satirlari boyle gitti
			# ve uc hafta sonra sebep adlandirmayan bir hatayla dondu
			# (2026-11-02, pars vfioctl/arsiv-2026-11.md). Birlestirmeden
			# ONCE gosterilir.
			lost=(${(f)"$(_pacnew_local_lines $f)"})
			if (( $? == 2 )); then
				print -P "          ${warn}yerel satirlar okunamadi${r} ${dim}(dosya okunamiyor; elle bak)${r}"
			elif (( $#lost )); then
				print -P "          ${warn}yerel, .pacnew'de yok (${#lost} satir):${r}"
				for line in $lost; do print -r -- "            $line"; done
			fi
		done
		# `-s` editoru sudoedit ile acar: editor KULLANICI olarak kosar,
		# root yalnizca geri yazma aninda devreye girer. `sudo -E pacdiff`
		# degil -- `-E` HOME'u ve EDITOR'u tasidigi icin nvim root olarak
		# kullanicinin config'ini yukler ve lazy'nin yazdigi her sey root'a
		# kalir (2026-08-30: ~/.local/share/nvim/lazy altinda 15 dosya).
		# `-b`: "ustune yaz" secilse de eski dosya .bak olarak kalir.
		print -P "    Birlestirmek icin: ${cmd}pacdiff -s -b${r}"
	else
		print -P "${ok}==> Yapilandirma temiz${r} ${dim}(birlestirilmemis .pacnew yok)${r}"
	fi

	local -i took=$(( SECONDS - start ))
	local sure
	if (( took >= 60 )); then
		sure="$(( took / 60 )) dk $(( took % 60 )) sn"
	else
		sure="${took} sn"
	fi
	print -P "${ok}==> Bitti${r} ${dim}(${sure})${r}"
}

# claude sarmalayicisi: parolasiz sudo penceresini claude'un omruyle sinirlar.
#
# Pencereyi ACMAZ, yalnizca kapatir. Acmak elle bir karar olarak kalmali:
# pencere acikken bu kullanici adina calisan her sey parolasiz root'a ulasiyor,
# oysa claude oturumlarinin cogu sudo'ya hic dokunmuyor. Acilis `csudo on`.
#
# Neden gerekli: kapatmayi bugun oturumun kendisi yapiyor. Unutursa ya da
# cakilirsa yetki bir sonraki logout'a kadar acik kaliyor -- tmpfs ve
# claude-sudo.service duruyor ama aradaki saatleri kapatan bir sey yoktu.
#
# Neden fonksiyon, PATH'e konan `claude` adli bir betik degil: sarmalayicinin
# isi yalnizca etkilesimli kabuktan baslatilan claude ile. PATH'teki bir ad her
# cagriyi yakalar (masaustu girdisi, betik, npx) ve gercek ikiliyi hangi
# sirayla buldugu makineye gore degisir.
#
# Trap'ler bu makinede olculdu (zsh 5.9, 2026-08-05):
#   - Yalniz EXIT yetmiyor: SIGINT ve SIGTERM'de HIC calismiyor (SIGHUP'ta
#     calisiyor). Terminali kapatmak disindaki her sonlanma kacardi.
#   - Sinyal yakalaninca zsh trap'ten sonra fonksiyona devam ediyor, yani EXIT
#     de ayrica calisiyor. Bayrak bu yuzden var.
#   - Bayrak GLOBAL olmali: EXIT trap'i fonksiyonun yerelleri yikildiktan sonra
#     kosuyor, `local` bir bayrak orada BOS gorunuyor ve koruma sessizce ise
#     yaramiyor. Bir `typeset -g` ile bes ayri sonlanma tek release veriyor.
#   - Trap'ler cikis kodunu bozmuyor; claude'un rc'si oldugu gibi donuyor.
function claude() {
	typeset -g _CLAUDE_SUDO_RELEASED=0
	trap '
		if (( ! _CLAUDE_SUDO_RELEASED )); then
			_CLAUDE_SUDO_RELEASED=1
			claude-sudo __release $$
		fi
	' EXIT INT HUP TERM

	# Tutamak, pencere kapaliyken de kaydediliyor: pencere cogu zaman claude
	# calisirken aciliyor (`! csudo on`), baslangicta degil.
	claude-sudo __hold $$

	command claude "$@"
}
