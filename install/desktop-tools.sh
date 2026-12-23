#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."
(( EUID != 0 )) || exit 2
tmp=$(mktemp -d)
trap 'rm -rf -- "$tmp"' EXIT
bin=$HOME/.local/bin
lib=$HOME/.local/lib
units=$HOME/.config/systemd/user
mkdir -p "$bin" "$lib" "$units" "$HOME/.config"
# Keep existing local overrides and private tasks.
seed() {
    mkdir -p "$(dirname "$2")"
    cp -R --update=none "$1" "$2"
}
download() {
    curl -fLsS --retry 2 "$1" -o "$tmp/archive"
    echo "$2  $tmp/archive" | sha256sum -c -
}
enable() {
    local unit src target dest
    for unit in "$@"; do
        if [[ -e share/systemd/user/$unit.service ]]; then
            seed "share/systemd/user/$unit.service" "$units/$unit.service"
        fi
        # Also works before the first login, without a user bus.
        src=$units/$unit.service
        target=graphical-session.target
        if [[ $unit == syncthing ]]; then
            src=/usr/lib/systemd/user/syncthing.service
            target=default.target
        fi
        test -f "$src"
        dest=$units/$target.wants/$unit.service
        mkdir -p "$units/$target.wants"
        [[ $dest -ef $src ]] || ln -s "$src" "$dest"
    done
}
case ${1:-} in
zed)
    mkdir "$tmp/zed"
    for item in dots/zed/*; do
        case $item in
            */tasks.json|*/debug.json) ./install/render.py "$item" "$tmp/zed/${item##*/}" ;;
            *) cp -R "$item" "$tmp/zed/" ;;
        esac
    done
    seed "$tmp/zed" "$HOME/.config/"
    seed dots/asm-lsp "$HOME/.config/"
    seed dots/zed/scripts/cph.py "$bin/cph"
    if [[ ! -e $bin/asm-lsp ]]; then
        download https://github.com/bergercookie/asm-lsp/releases/download/v0.10.1/asm-lsp-x86_64-unknown-linux-gnu.tar.gz \
            2a2f386c10348e365df484d5c66d084813e7dbf8ab4e9eb7a7cc0bb0acf2f8f8
        tar -xzf "$tmp/archive" -C "$tmp" asm-lsp
        install -m755 "$tmp/asm-lsp" "$bin/"
    fi ;;
tools)
    seed bin/zen-glass-mode "$bin/"
    g++ -std=c++23 -O2 share/src/yt-download.cpp -o "$tmp/yt-download"
    seed "$tmp/yt-download" "$bin/"
    seed share/man/man1/yt-download.1 "$HOME/.local/share/man/man1/yt-download.1" ;;
downloads)
    seed bin/downloads-sorter "$bin/"
    enable downloads-sorter ;;
stayfree)
    [[ -x /usr/bin/stayfree ]]
    seed bin/stayfree-niri "$bin/"
    seed bin/stayfree-niri-bridge "$bin/"
    seed share/stayfree-niri "$lib/"
    ./install/render.py share/applications/stayfree-desktop.desktop "$tmp/stayfree.desktop"
    seed "$tmp/stayfree.desktop" "$HOME/.local/share/applications/stayfree-desktop.desktop"
    enable stayfree-niri-bridge stayfree ;;
activitywatch)
    seed share/activitywatch-niri "$lib/"
    aw=$lib/activitywatch-niri/activitywatch
    if [[ ! -x $aw/aw-server/aw-server ]]; then
        download https://github.com/ActivityWatch/activitywatch/releases/download/v0.13.2/activitywatch-v0.13.2-linux-x86_64.zip \
            8f62b10babf8a8f108cbdf7267c02fbc1ce2a970fa9535f230b3416b803e3360
        unzip -q "$tmp/archive" 'activitywatch/aw-server/*' -d "$tmp"
        seed "$tmp/activitywatch" "$lib/activitywatch-niri/"
        test -x "$aw/aw-server/aw-server"
    fi
    seed share/systemd/user/activitywatch-local.service "$units/"
    enable activitywatch-niri activitywatch-counts ;;
syncthing) enable syncthing ;;
*) exit 2 ;;
esac
