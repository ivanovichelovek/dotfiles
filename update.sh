#!/usr/bin/env bash
set -euo pipefail
cd -- "$(dirname -- "$0")"
if (( EUID == 0 )); then echo "Запускайте от обычного пользователя" >&2; exit 1; fi
dry=0
if [[ ${1:-} == --dry-run ]]; then dry=1; shift; fi
target=${1:-all}
if (( $# )); then shift; fi
run() {
    if (( dry )); then printf '  %q' "$@"; echo; else "$@"; fi
}
installed() { pacman -Q "$1" >/dev/null 2>&1; }
update_one() {
    case $1 in
        system) run sudo pacman -Syu ;;
        aur) run yay -Sua --devel --ignore noctalia-github,ayugram-desktop-glass,random-wallpaper,yamusic-rs-bin ;;
        niri)
            if installed niri-git && ! /usr/bin/niri --version >/dev/null 2>&1; then
                run yay -S --rebuild niri-git || return 1
            fi
            run niri validate -c "$PWD/dots/niri/config.kdl" ;;
        noctalia)
            if [[ ${2:-} == --check ]]; then
                run git ls-remote --exit-code https://github.com/noctalia-dev/noctalia.git refs/heads/main
            else
                run yay -S --devel noctalia-git
            fi ;;
        ayugram) run ./pkgs/ayugram-glass/update.sh "${@:2}" ;;
        music) run ./pkgs/yamusic-rs/update.sh "${@:2}" ;;
        zen) run sudo ./install/zen-install.sh --user "$(id -un)" ;;
        wallpaper) run ./install/update-wallpaper.sh ;;
        flatpak) run flatpak update ;;
        config) run git pull --ff-only ;;
        *) echo "Неизвестная команда: $1" >&2; return 2 ;;
    esac
}
if [[ $target == -h || $target == --help ]]; then
    echo "Usage: ./update.sh [--dry-run] [all|system|aur|niri|noctalia|ayugram|music|zen|wallpaper|flatpak|config]"
    echo "AyuGram: ./update.sh ayugram [--check-libs|--repair|--check|--cached-check]"
    exit 0
fi
if (( $# )) && [[ "$target $*" != 'ayugram --check-libs' && "$target $*" != 'ayugram --repair' && "$target $*" != 'ayugram --check' && "$target $*" != 'ayugram --cached-check' && "$target $*" != 'noctalia --check' && "$target $*" != 'music --check' ]]; then exit 2; fi
if [[ $target != all ]]; then
    update_one "$target" "$@"
    if [[ $target == system || $target == aur ]] && installed ayugram-desktop-glass; then
        update_one ayugram --repair
    fi
    exit 0
fi
update_one system
steps=()
if command -v yay >/dev/null; then steps+=(aur); elif pacman -Qm | grep . >/dev/null; then echo 'AUR: требуется yay' >&2; fi
if installed niri-git || installed niri; then steps+=(niri); fi
# Installed noctalia-git is handled once by yay -Sua --devel.
if installed noctalia-github; then steps+=(noctalia); fi
if installed yamusic-rs-bin; then steps+=(music); fi
if installed ayugram-desktop-glass; then steps+=(ayugram); fi
if [[ -f /opt/zen/application.ini ]]; then steps+=(zen); fi
if installed random-wallpaper || [[ -x $HOME/.local/bin/random-wallpaper ]]; then steps+=(wallpaper); fi
if command -v flatpak >/dev/null; then steps+=(flatpak); fi
failed=()
for item in "${steps[@]}"; do
    echo "==> $item"
    update_one "$item" || failed+=("$item")
done
if (( ${#failed[@]} )); then echo "Ошибки: ${failed[*]}" >&2; exit 1; fi
