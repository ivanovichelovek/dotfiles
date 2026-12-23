#!/usr/bin/env bash
set -euo pipefail
cd -- "$(dirname -- "$0")"
root=$PWD
case ${1:-} in --check|--build-local|'') ;; *) exit 2 ;; esac
work=$(mktemp -d "$root/.build.XXXXXXXX")
trap 'rm -rf -- "$work"' EXIT
cp PKGBUILD "$work/"
cd "$work"
export BUILDDIR=$work PKGDEST=$work SRCDEST=$work TMPDIR=$work
curl -fsSL --retry 3 --max-time 60 https://api.github.com/repos/SpolzerMod/yamusic-rs/releases/latest -o release.json
python3 - <<'PY'
import json, re
from pathlib import Path
release = json.loads(Path("release.json").read_text())
version = release["tag_name"].removeprefix("v")
if not re.fullmatch(r"[0-9]+(?:\.[0-9]+)+", version):
    raise SystemExit("Unexpected release tag")
assets = {a["name"]: a.get("digest") for a in release["assets"]}
p = Path("PKGBUILD")
recipe = re.sub(r"(?m)^pkgver=.*", "pkgver=" + version, p.read_text())
for arch, deb in [("x86_64", "amd64"), ("aarch64", "arm64")]:
    digest = assets.get(f"yamusic-rs_{version}-1_{deb}.deb")
    if not digest or not re.fullmatch(r"sha256:[a-f0-9]{64}", digest):
        raise SystemExit("Missing release checksum for " + deb)
    key = "sha256sums_" + arch
    recipe = re.sub(r"(?m)^" + key + "=.*", key + "=(" + digest[7:] + ")", recipe)
p.write_text(recipe)
PY
package=$(makepkg --packagelist)
[[ $package == "$work"/yamusic-rs-bin-*.pkg.tar.zst ]]
echo "${package##*/}"
if [[ ${1:-} == --check ]]; then makepkg --verifysource; exit; fi
installed=$(pacman -Q yamusic-rs-bin 2>/dev/null || :)
if [[ -z ${1:-} && -n $installed ]]; then
    version=$(awk -F= '/^pkgver=/ {print $2}' PKGBUILD)
    if (( $(vercmp "$version-1" "${installed#* }") <= 0 )); then exit 0; fi
fi
if [[ ${1:-} == --build-local ]]; then
    makepkg
    mkdir -p "$root/packages"
    mv "$package" "$root/packages/current.pkg.tar.zst"
else
    makepkg --syncdeps
    sudo pacman -U "$package"
fi
