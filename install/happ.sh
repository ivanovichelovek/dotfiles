#!/usr/bin/env bash
# Run as the desktop user. Never replace package-owned files.
set -euo pipefail
root=$(cd "$(dirname "$0")/.." && pwd)
data=${XDG_DATA_HOME:-$HOME/.local/share}
link_launcher() {
    local src=$1 dst=$2
    if [[ $src -ef $dst ]]; then return; fi
    mkdir -p "$(dirname "$dst")"
    ln -sT --backup=numbered "$src" "$dst"
}
link_launcher "$root/bin/happ" "$HOME/.local/bin/happ"
link_launcher "$root/share/applications/Happ.desktop" "$data/applications/Happ.desktop"
if command -v update-desktop-database >/dev/null; then
    update-desktop-database "$data/applications"
fi
