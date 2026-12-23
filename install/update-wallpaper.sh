#!/usr/bin/env bash
set -euo pipefail
if pacman -Q random-wallpaper >/dev/null 2>&1; then
    repo=https://github.com/ivanovichelovek/RandomWallpaper/releases
    url=$(curl -fsSL --retry 3 --max-time 60 -o /dev/null -w '%{url_effective}' "$repo/latest")
    tag=${url##*/}
    [[ $tag =~ ^v?[0-9]+(\.[0-9]+)+$ ]]
    work=$(mktemp -d)
    trap 'rm -rf -- "$work"' EXIT
    cd "$work"
    curl -fsSL --retry 3 "$repo/download/$tag/SHA256SUMS" -o SHA256SUMS
    pkg=$(awk '$2 ~ /^random-wallpaper-[0-9.]+-[0-9]+-x86_64.pkg.tar.zst$/ {print $2}' SHA256SUMS)
    [[ $pkg =~ ^random-wallpaper-([0-9.]+-[0-9]+)-x86_64\.pkg\.tar\.zst$ ]]
    version=${BASH_REMATCH[1]}
    installed=$(pacman -Q random-wallpaper)
    if (( $(vercmp "$version" "${installed#* }") <= 0 )); then exit 0; fi
    curl -fsSL --retry 3 "$repo/download/$tag/$pkg" -o "$pkg"
    awk -v pkg="$pkg" '$2==pkg' SHA256SUMS | sha256sum --check -
    [[ $(pacman -Qp "$pkg") == "random-wallpaper $version" ]]
    sudo pacman -U "$pkg"
elif [[ -x $HOME/.local/bin/random-wallpaper ]]; then
    uv tool install --force --reinstall-package randomwallpaper git+https://github.com/ivanovichelovek/RandomWallpaper.git
else
    echo 'RandomWallpaper отсутствует' >&2
    exit 1
fi
