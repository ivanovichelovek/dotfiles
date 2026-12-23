#!/usr/bin/env bash
set -euo pipefail
cd -- "$(dirname -- "$0")"
case ${1:-} in
    --check|--build-local|'') ;;
    *) exit 2 ;;
esac
cache=${XDG_CACHE_HOME:-$HOME/.cache}/dotfiles/noctalia
mkdir -p "$cache"
exec 9>"$cache/lock"
flock -n 9 || exit 1
git init -q --bare "$cache/source.git"
repo() { git --git-dir="$cache/source.git" "$@"; }
repo fetch --depth=1 https://github.com/noctalia-dev/noctalia.git refs/heads/main
commit=$(repo rev-parse FETCH_HEAD)
version=$(repo show "$commit:VERSION" | tr -d '[:space:]')
[[ $version =~ ^[0-9]+(\.[0-9]+)+$ ]]
version+=.r$(repo show -s --format=%ct "$commit").g${commit:0:12}
echo "Noctalia GitHub main: $version" >&2
if [[ ${1:-} == --check ]]; then exit 0; fi
if [[ -z ${1:-} && $(pacman -Q noctalia-github 2>/dev/null || :) == "noctalia-github $version-1" ]] &&
    /usr/bin/noctalia --version >/dev/null 2>&1; then exit 0; fi
work=$(mktemp -d "$cache/build.XXXXXXXX")
trap 'rm -rf -- "$work"' EXIT
repo archive --format=tar --prefix=noctalia/ "$commit" > "$work/noctalia.tar"
digest=$(sha256sum "$work/noctalia.tar")
sed -e "s/^pkgver=.*/pkgver=$version/" -e "s/'SKIP'/'${digest%% *}'/" PKGBUILD > "$work/PKGBUILD"
out=$PWD/packages
cd "$work"
export BUILDDIR=$work PKGDEST=$work SRCDEST=$work TMPDIR=$work
args=()
if [[ -z ${1:-} ]]; then args+=(--syncdeps); fi
makepkg "${args[@]}"
pkg=$(makepkg --packagelist)
[[ -f $pkg && $pkg == "$work"/noctalia-github-*.pkg.tar.zst ]]
pacman -Qp "$pkg"
mkdir -p "$out"
mv "$pkg" "$out/current.pkg.tar.zst"
if [[ -z ${1:-} ]]; then sudo pacman -U "$out/current.pkg.tar.zst"; fi
