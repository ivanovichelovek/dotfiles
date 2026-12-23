#!/usr/bin/env bash
#
# Provision a clean Arch install with niri + noctalia and this config.
#
# Assumes the base system is already there:
#   base base-devel linux linux-firmware linux-headers vim grub
#   efibootmgr networkmanager
#
# Run it with sudo, from your normal user account:
#
#   sudo ./install/bootstrap.sh
#
# Everything user-facing (AUR builds, shell change, symlinks) is done as the
# user who invoked sudo — never as root. AUR packages CANNOT be built as root,
# so this script refuses to run without $SUDO_USER.
#
set -euo pipefail

SCRIPT_DIR=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)
REPO_ROOT=$(cd -- "$SCRIPT_DIR/.." && pwd)
MODULES=(system fonts aur noctalia music ayugram zen shell wallpapers neovim
         niri fish tools terminal apps greeter mouse services)
ONLY=
PLAN=0
source "$SCRIPT_DIR/lib/options.sh"

selected=()
for name in "${MODULES[@]}"; do
    [[ -z $ONLY || $ONLY == "$name" ]] || continue
    case $name in
        niri|fish|tools|terminal|apps) if (( SKIP_LINK )); then continue; fi ;;
        greeter) if (( SKIP_GREETER )) || [[ $GREETER == none ]]; then continue; fi ;;
        fonts) if [[ -z $ONLY ]]; then continue; fi ;; # included in system
        aur) if (( SKIP_AUR )); then continue; fi ;;
        # Full installs already include noctalia-git in the AUR group.
        noctalia) if (( SKIP_AUR )) || [[ -z $ONLY ]]; then continue; fi ;;
        wallpapers) if (( SKIP_WALLPAPERS )); then continue; fi ;;
    esac
    selected+=("$name")
done
if (( ! ${#selected[@]} )); then
    echo "Unknown or disabled module: $ONLY" >&2
    exit 2
fi
if (( PLAN )); then
    printf '%s\n' "${selected[@]}"
    exit 0
fi
source "$SCRIPT_DIR/lib/context.sh"
source "$SCRIPT_DIR/lib/packages.sh"
source "$SCRIPT_DIR/lib/fonts.sh"
if [[ -z $ONLY || $ONLY == system || $ONLY == niri ]]; then
    source "$SCRIPT_DIR/lib/hardware.sh"
fi
for name in "${selected[@]}"; do
    source "$SCRIPT_DIR/modules/$name.sh"
done
if [[ -z $ONLY ]]; then
    source "$SCRIPT_DIR/lib/summary.sh"
elif (( ${#TODO[@]} )); then
    printf 'TODO  %s\n' "${TODO[@]}"
fi
