#!/usr/bin/env bash
# No network, root commands or active desktop session needed.
set -euo pipefail
cd "$(dirname "$0")/.."
(( EUID != 0 )) || { echo "Run the tests as an ordinary user" >&2; exit 1; }
scratch=$(mktemp -d)
trap 'rm -rf -- "$scratch"' EXIT
export HOME="$scratch/test user" XDG_CONFIG_HOME="$scratch/test user/.config"
export XDG_DATA_HOME="$HOME/.local/share" XDG_STATE_HOME="$HOME/.local/state"
unset DBUS_SESSION_BUS_ADDRESS XDG_RUNTIME_DIR NIRI_SOCKET
mkdir -p "$HOME" "$scratch/repo"
for file in dotfiles *.sh install/*.sh install/{lib,modules}/*.sh tests/*.sh; do
    bash -n "$file"
done
(
    mkdir -p "$HOME/.local/bin" "$XDG_DATA_HOME/applications"
    echo previous > "$HOME/.local/bin/happ"
    ./install/happ.sh
    ./install/happ.sh
    [[ $(cat "$HOME/.local/bin/happ.~1~") == previous ]]
    [[ ! -e $HOME/.local/bin/happ.~2~ ]]
    desktop="$XDG_DATA_HOME/applications/Happ.desktop"
    [[ $desktop -ef share/applications/Happ.desktop ]]
    grep -Fxq 'Exec=/usr/bin/env QT_QPA_FONTDIR=/usr/share/fonts/noto /opt/happ/bin/Happ %f' "$desktop"
    if command -v desktop-file-validate >/dev/null; then desktop-file-validate "$desktop"; fi
    source install/lib/checks.sh
    check_happ_launchers
    mkdir -p "$XDG_CONFIG_HOME/Happ"
    echo untouched > "$XDG_CONFIG_HOME/Happ/subs.db"
    unlink "$desktop"
    if check_happ_launchers 2>/dev/null; then exit 1; fi
    [[ ! -e $desktop ]]
    ./install/happ.sh
    check_happ_launchers
    ln -sfn "$HOME/missing" "$HOME/.local/bin/happ"
    if check_happ_launchers 2>/dev/null; then exit 1; fi
    ./install/happ.sh
    check_happ_launchers
    [[ $(cat "$XDG_CONFIG_HOME/Happ/subs.db") == untouched ]]
    sed 's|/opt/happ/bin/Happ|"$HOME/mock-happ"|' "$HOME/.local/bin/happ" > "$HOME/test-happ"
    printf '%s\n' '#!/bin/sh' 'test "$QT_QPA_FONTDIR" = /usr/share/fonts/noto && test "$#" = 1 && test "$1" = "test file"' > "$HOME/mock-happ"
    chmod +x "$HOME/mock-happ"
    sh "$HOME/test-happ" "test file"
)
for name in $(./dotfiles list); do
    [[ -s install/modules/$name.sh && $(./dotfiles plan "$name") == "$name" ]]
done
if ./dotfiles plan ../bad 2>/dev/null; then exit 1; fi
if ./dotfiles plan --skip-link --skip-greeter --skip-aur | grep -Ex 'apps|fish|niri|tools|terminal|aur|noctalia|greeter'; then exit 1; fi
./dotfiles update --dry-run niri >/dev/null
(
    source install/lib/ayugram-deps.sh
    pacman() {
        case $1 in
            -Si) [[ $state == repo ]] ;;
            -Q) [[ $state == installed ]] ;;
            -S) printf '%s\n' "$*" ;;
            *) exit 1 ;;
        esac
    }
    install_archived_owt() { echo archive; }
    for state in repo installed missing; do
        out=$(install_ayugram_deps git libtg_owt)
        case $state in
            repo) [[ $out == "-S --needed --noconfirm git libtg_owt" ]] ;;
            installed) [[ $out == "-S --needed --noconfirm git" ]] ;;
            missing) [[ $out == $'-S --needed --noconfirm git\narchive' ]] ;;
        esac
    done
)
source install/lib/packages.sh
./dotfiles packages arch >"$scratch/default-arch"
./dotfiles packages fonts >"$scratch/fonts"
grep -qx ttf-jetbrains-mono-nerd "$scratch/fonts"
while read -r font; do
    [[ $font == "# "* ]] || grep -qxF "$font" "$scratch/default-arch"
done <"$scratch/fonts"
(
    source install/lib/fonts.sh
    USER_HOME="$HOME"
    REPO_ROOT=$PWD
    as_user() { "$@"; }
    fc-cache() { :; }
    step_ask() { return 0; }
    pacman() { [[ " $* " == *" ttf-roboto "* ]]; }
    SCRIPT_DIR="$PWD/install"
    name=CustomTkinter_shapes_font.otf
    dst="$HOME/.local/share/fonts/$name"
    source install/modules/fonts.sh
    cmp "$dst" "share/fonts/customtkinter/$name"
    mkdir -p "$HOME/.fonts"
    mv "$dst" "$HOME/.fonts/$name"
    install_shapes_font
    [[ ! -e $dst ]]
)
steam_vulkan gpu_packages none
[[ ${gpu_packages[*]} == 'vulkan-swrast lib32-vulkan-swrast' ]]
steam_vulkan gpu_packages intel nvidia
[[ ${gpu_packages[*]} == lib32-vulkan-intel ]]
steam_vulkan gpu_packages amd
[[ ${gpu_packages[*]} == lib32-vulkan-radeon ]]
for manifest in install/packages/*.list; do
    group=${manifest##*/}
    ./dotfiles packages "${group%.list}" >/dev/null
done

# Use a clean subset of the checkout, without machine-specific files.
cp -R dotfiles update.sh install "$scratch/repo/"
cd "$scratch/repo"
rm -f install/packages/*.local
(
    SCRIPT_DIR=$PWD/install
    source install/lib/packages.sh
    SKIP_AUR=0
    step_ask() { return 0; }
    info() { :; }
    step() { :; }
    yay() { exit 1; }
    pacman() { return 1; }
    as_user() { [[ $1 == yay && $2 == -S ]]; }
    set --
    source install/modules/aur.sh
    [[ $(printf '%s\n' "${AUR_PKGS[@]}" | grep -cx noctalia-git) == 1 ]]
    source install/modules/noctalia.sh
    [[ ${AUR_PKGS[*]} == noctalia-git ]]
)
mkdir "$scratch/mock"
printf '%s\n' '#!/bin/bash' '[[ $1 == -Q && $2 == "$VM_PACKAGE" ]]' >"$scratch/mock/pacman"
printf '%s\n' '#!/bin/bash' 'exit 1' >"$scratch/mock/yay"
chmod +x "$scratch/mock/"*
for driver in noctalia-git noctalia-github; do
    plan=$(PATH="$scratch/mock:$PATH" VM_PACKAGE=$driver ./dotfiles update --dry-run all)
    [[ $plan == *"yay  -Sua  --devel"* ]]
    if [[ $driver == noctalia-git ]]; then
        [[ $plan != *noctalia-git,* && $plan != *"noctalia-git\,"* && $plan != *"==> noctalia"* ]]
    else
        [[ $plan == *"yay  -S  --devel  noctalia-git"* ]]
    fi
done
[[ $(./dotfiles update --dry-run noctalia --check) == *"git  ls-remote"* ]]
printf '%s\n' '-thunderbird' 'test-local' 'test-local' >install/packages/arch.local
./dotfiles packages arch >"$scratch/packages"
[[ $(grep -xc test-local "$scratch/packages") == 1 ]]
if grep -qx thunderbird "$scratch/packages"; then exit 1; fi
echo '--bad-flag' >install/packages/arch.local
if ./dotfiles packages arch >/dev/null 2>&1; then exit 1; fi
cd - >/dev/null
mkdir -p "$scratch/repo/dots/niri/config.d"
cp dots/niri/config.kdl "$scratch/repo/dots/niri/"
for f in dots/niri/config.d/*.kdl*; do
    case $f in */05-local-output.kdl|*/99-local.kdl) continue ;; esac
    cp "$f" "$scratch/repo/dots/niri/config.d/"
done
cp -R dots/{qt,zed,asm-lsp,ghostty,telegram,yazi} "$scratch/repo/dots/"
mkdir "$scratch/repo/dots/happ"
cp dots/happ/*.json "$scratch/repo/dots/happ/"
mkdir -p "$scratch/repo/dots/noctalia/plugins" "$scratch/repo/dots/fish"
cp dots/noctalia/{bar,launcher,settings}.toml "$scratch/repo/dots/noctalia/"
cp -R share bin "$scratch/repo/"
cd "$scratch/repo"
SCRIPT_DIR=$PWD/install REPO_ROOT=$PWD USER_HOME=$HOME
source install/lib/helpers.sh
ASSUME_YES=1 PANEL_CONN= PANEL_SCALE= PANEL_LOGICAL_W= RANDOM_WALLPAPER_REPO=unused
TODO=()
# Simulate the missing external wallpaper package and a pre-login session.
pacman() { return 1; }
as_user() {
    case $1 in
        uv|systemctl|gtk-update-icon-cache|update-desktop-database) return 1 ;;
        mkdir|ln|cp|mv|rm|niri|"$SCRIPT_DIR/render.py"|"$SCRIPT_DIR/plugin-source.py"|"$SCRIPT_DIR/happ.sh") "$@" ;;
        *) echo "Unexpected command: $1" >&2; exit 1 ;;
    esac
}
mkdir -p "$HOME/.local/bin"
touch "$HOME/.local/bin/asm-lsp"
for pass in 1 2; do
    link_cli
    [[ $("$HOME/.local/bin/dotfiles" plan fish) == fish ]]
    for module in fish niri terminal apps; do
        source "install/modules/$module.sh" >/dev/null
    done
    ./install/desktop-tools.sh zed
    ./install/desktop-tools.sh downloads
    ./install/render.py share/applications/stayfree-desktop.desktop "$scratch/launcher-$pass.desktop"
    if command -v desktop-file-validate >/dev/null; then
        desktop-file-validate "$scratch/launcher-$pass.desktop"
    fi
    ./install/plugin-source.py
    [[ ! -e $HOME/.local/share/applications/stayfree-desktop.desktop ]]
    [[ -f $HOME/.config/systemd/user/graphical-session.target.wants/downloads-sorter.service ]]
    [[ -f $HOME/.config/systemd/user/graphical-session.target.wants/focused-app-watch.service ]]
    [[ -f $HOME/.config/ghostty/config.ghostty && -f $HOME/.config/yazi/yazi.toml ]]
    if (( pass == 1 )); then
        echo '{"local":true}' >"$HOME/.config/zed/settings.json"
        echo '# local' >>"$HOME/.local/state/noctalia/settings.toml"
    fi
done
grep -q 'local' "$HOME/.config/zed/settings.json"
grep -q '# local' "$HOME/.local/state/noctalia/settings.toml"
grep -Fq "$HOME/.config/zed/scripts" "$HOME/.config/zed/tasks.json"
grep -Fq "$HOME/.local/share/Happ" "$HOME/.config/Happ/routing.json"
grep -Fq '@HOME@' dots/zed/tasks.json
if command -v niri >/dev/null; then niri validate -c "$PWD/dots/niri/config.kdl"; fi
echo 'Installation tests passed'
