# Read-only component checks, also used by doctor.sh.
check_niri() {
    niri --version && niri validate -c "$PWD/dots/niri/config.kdl"
}

check_ayugram() {
    local lock=pkgs/ayugram-glass/.update.lock
    if [[ -f $lock ]] && ! flock -n -s 8 8<"$lock"; then
        echo "Обновление AyuGram уже идёт. Повторите проверку после сборки." >&2
        return 3
    fi
    ./update.sh ayugram --check-libs
}

check_happ_launchers() {
    local cli="$HOME/.local/bin/happ"
    local desktop="${XDG_DATA_HOME:-$HOME/.local/share}/applications/Happ.desktop"
    local failed=0
    if [[ ! -x $cli || ! $cli -ef bin/happ ]]; then
        echo "Happ — проверьте команду $cli" >&2
        failed=1
    fi
    if [[ ! -r $desktop || ! $desktop -ef share/applications/Happ.desktop ]]; then
        echo "Happ — проверьте ярлык $desktop" >&2
        failed=1
    fi
    return "$failed"
}

check_happ() {
    if [[ ! -x /opt/happ/bin/Happ ]]; then
        echo "Не найден /opt/happ/bin/Happ. Проверьте пакет happ-desktop-bin." >&2
        return 1
    fi
    if ! check_happ_launchers; then
        echo "Для восстановления ярлыков запустите ./install/happ.sh" >&2
        return 1
    fi
    if [[ ! $(type -P happ) -ef bin/happ ]]; then
        echo 'Для команды happ поставьте ~/.local/bin перед /usr/bin в PATH.' >&2
        return 1
    fi
    if [[ ! -r /usr/share/fonts/noto/NotoSans-Regular.ttf || ! -r /usr/share/fonts/noto/NotoColorEmoji.ttf ]]; then
        echo "Проверьте шрифты Noto командой ./dotfiles install fonts" >&2
        return 1
    fi
    echo "Happ — команда, ярлык и шрифты Noto в порядке"
}

check_component() {
    case $1 in
        niri) check_niri ;;
        noctalia) command -v noctalia && ./install/plugin-source.py ;;
        ayugram) check_ayugram ;;
        happ) check_happ ;;
        music) pacman -Q yamusic-rs-bin ;;
        zen) test -x /opt/zen/zen && test -f /opt/zen/application.ini ;;
        system) pacman -Dk ;;
        aur) command -v yay ;;
        services)
            local system user
            system=$(systemctl --failed --plain --no-legend --no-pager) || return 1
            user=$(systemctl --user --failed --plain --no-legend --no-pager) || return 1
            if [[ -n $system || -n $user ]]; then printf '%s\n' "$system" "$user"; return 1; fi
            echo "Нет служб в состоянии failed" ;;
        *) echo "Цели проверки — niri, noctalia, ayugram, happ, music, zen, system, aur, services" >&2; return 2 ;;
    esac
}
