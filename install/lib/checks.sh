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

check_component() {
    case $1 in
        niri) check_niri ;;
        noctalia) command -v noctalia && ./install/plugin-source.py ;;
        ayugram) check_ayugram ;;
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
        *) echo "Цели проверки — niri, noctalia, ayugram, music, zen, system, aur, services" >&2; return 2 ;;
    esac
}
