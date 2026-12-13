-- =======================================================
-- OTOMATİK BAŞLATMA
-- =======================================================

hl.on("hyprland.start", function()
    -- Sistem servisleri
    hl.exec_cmd("dbus-update-activation-environment --systemd --all")
    hl.exec_cmd("systemctl --user import-environment DISPLAY WAYLAND_DISPLAY")
    hl.exec_cmd("systemctl --user start hyprpolkitagent")
    -- root olarak yükselen GUI uygulamalarının (rpi-imager vb.) Xwayland'e erişebilmesi icin
    hl.exec_cmd("sleep 2 && xhost +si:localuser:root")

    -- Duvar kağıdı
    hl.exec_cmd("awww-daemon")
    -- hl.exec_cmd("hyprpaper")

    -- Arayüz
    -- stdout/stderr journal'a: exec_cmd onları /dev/null'a bağlıyor, waybar'ın
    -- uyarıları hiçbir yerde kalmıyordu. Oku: journalctl -t waybar
    hl.exec_cmd("systemd-cat -t waybar waybar")
    hl.exec_cmd("mako")
    hl.exec_cmd("hypridle")
    -- Düşük pil bildirimi. Eşik burada değil UPower'da (/etc/UPower/UPower.conf);
    -- betiğin tek işi WarningLevel'ı dinleyip mako'ya yazmak — dinleyen o abone
    -- bu makinede hiç yoktu, %20'de hiçbir şey olmamasının sebebi buydu.
    -- Makine koruması gerekmiyor: pili olmayan makinede DisplayDevice'ın Type'ı
    -- Battery değil ve betik hemen çıkıyor.
    hl.exec_cmd("~/.config/scripts/batwarn.py")
    -- Pilde 60 Hz, fişte yerel mod — yalnız fiş takılıp çekildiğinde ve
    -- girişte; arada SUPER+H kazanır. Pilsiz makinede hemen çıkar.
    -- Oku: journalctl -t refreshrate-auto
    hl.exec_cmd("systemd-cat -t refreshrate-auto ~/.config/scripts/refreshrate-auto.py")

    -- Pano
    hl.exec_cmd("wl-paste --type text --watch cliphist store")
    hl.exec_cmd("wl-paste --type image --watch cliphist store")

    -- RGB ve cihazlar — cihazların bulunduğu makinede. openrgb ikilisi her
    -- yerde kurulu olabildiği için yetenek testi ayırt etmiyor, olgu cihazın
    -- kendisi; bu yüzden host tablosundan geliyor.
    if host.rgb_devices then
        hl.exec_cmd("openrgb --server")
        hl.exec_cmd("sleep 3 && openrgb -p pars-white")
        hl.exec_cmd("sleep 5 && ~/.config/scripts/razer start &")
        -- hl.exec_cmd("polychromatic-tray-applet")
        -- hl.exec_cmd("sleep 7 && razer-cli -e reactive,4 brightness,25 -c FFFFFF")
    end
    -- hl.exec_cmd("hyprpm reload")

    -- GTK teması
    hl.exec_cmd("gsettings set org.gnome.desktop.interface gtk-theme 'Tokyonight-Dark'")
    hl.exec_cmd("gsettings set org.gnome.desktop.wm.preferences theme 'Tokyonight-Dark'")
    hl.exec_cmd("gsettings set org.gnome.desktop.interface color-scheme 'prefer-dark'")
    hl.exec_cmd("gsettings set org.gnome.desktop.interface icon-theme 'Qogir-Dark'")
    hl.exec_cmd("gsettings set org.gnome.desktop.interface cursor-theme 'Mocu-White-Right'")
    hl.exec_cmd("gsettings set org.gnome.desktop.interface cursor-size 24")
    hl.exec_cmd("gsettings set org.gnome.desktop.interface font-name 'Ubuntu Nerd Font Regular 10'")
    hl.exec_cmd("gsettings set org.gnome.desktop.wm.preferences button-layout ''")
end)
