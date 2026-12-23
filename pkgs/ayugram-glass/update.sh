#!/usr/bin/env bash
set -euo pipefail
cd -- "$(dirname -- "$0")"
root=$PWD
case ${1:-} in
    --check|--cached-check|--build-local|'') ;;
    *) echo "Использование: ./update.sh [--check|--cached-check|--build-local]" >&2; exit 2 ;;
esac
exec 9>.update.lock
flock -n 9 || { echo "Обновление уже запущено" >&2; exit 1; }
work=$(mktemp -d "$root/.update.XXXXXXXX")
trap 'rm -rf -- "$work"' EXIT
export BUILDDIR=$work PKGDEST=$work SRCDEST=$work TMPDIR=$work
if [[ ${1:-} != --build-local ]]; then
    repo=${XDG_CACHE_HOME:-$HOME/.cache}/ayugram-glass/aur.git
    aur() { git --git-dir="$repo" "$@"; }
    if [[ ${1:-} != --cached-check ]]; then
        git init --bare -q "$repo"
        aur -c http.version=HTTP/1.1 fetch https://aur.archlinux.org/ayugram-desktop.git refs/heads/master:refs/heads/master
    fi
    base=$(cat aur-base)
    target=$(aur rev-parse refs/heads/master)
    aur merge-base --is-ancestor "$base" "$target"
    aur show "$base:PKGBUILD" > "$work/base"
    aur show "$target:PKGBUILD" > "$work/new"
fi
cp -r patches PKGBUILD "$work/"
cd "$work"
if [[ -d ${AYUGRAM_CACHE:-$root} ]]; then
    for archive in "${AYUGRAM_CACHE:-$root}"/{AyuGram-*,td-*}.tar.gz; do
        [[ ! -f $archive ]] || cp -- "$archive" .
    done
fi
if [[ ${1:-} == --build-local ]]; then
    makepkg -f --noconfirm
    package=$(makepkg --packagelist)
    [[ $package == "$work"/ayugram-desktop-glass-*.pkg.tar.zst && $package != *$'\n'* ]]
    mkdir -p "$root/packages"
    mv -- "$package" "$root/packages/"
    exit 0
fi
# Keep release bumps separate from adjacent changes to pkgname and pkgdesc.
for key in pkgver pkgrel; do
    value=$(grep -E "^$key=[0-9a-zA-Z._+]+"'$' new)
    [[ $value != *$'\n'* ]]
    sed -i "s/^$key=.*/$value/" base PKGBUILD
done
if ! git merge-file PKGBUILD base new; then
    cat PKGBUILD >&2
    echo "Конфликт с AUR. Проверьте PKGBUILD." >&2
    exit 1
fi
diff -u "$root/PKGBUILD" PKGBUILD || [[ $? == 1 ]]
grep -qx 'pkgname=ayugram-desktop-glass' PKGBUILD
grep -Fq 'options=(!debug)' PKGBUILD
grep -Fq '"$startdir"/patches/*.patch' PKGBUILD
if [[ -z ${1:-} && $base != "$target" ]]; then
    read -rp 'Продолжить с этим рецептом AUR? [y/N] ' answer
    [[ $answer == [yY] ]] || exit 1
fi
makepkg --printsrcinfo > .SRCINFO
package=$(makepkg --packagelist)
[[ $package == "$work"/ayugram-desktop-glass-*.pkg.tar.zst && $package != *$'\n'* ]]
echo "Пакет: ${package##*/}"
if [[ -n ${1:-} ]]; then
    makepkg --nodeps --nobuild
    exit 0
fi
store=$root/packages
mkdir -p "$store"
installed=$(pacman -Q ayugram-desktop-glass 2>/dev/null || true)
if [[ -n $installed ]]; then
    current=$store/ayugram-desktop-glass-${installed#* }-$(uname -m).pkg.tar.zst
    if [[ ${package##*/} == "${current##*/}" ]]; then
        echo "Эта версия уже установлена."
        exit 0
    fi
    bsdtar -xOf "$current" usr/bin/AyuGram | cmp - /usr/bin/AyuGram || {
        echo "Нет точной копии установленного пакета в $store. Установка отменена." >&2
        exit 1
    }
fi
makepkg --syncdeps
pacman -Qp "$package"
sudo pacman -U "$package"
mv -- "$package" "$store/"
cp PKGBUILD .SRCINFO "$root/"
printf '%s\n' "$target" > "$root/aur-base"
for old in "$store"/ayugram-desktop-glass-*.pkg.tar.zst; do
    [[ $old == "${current:-}" || $old == "$store/${package##*/}" ]] || rm -- "$old"
done
echo "Готово. Перезапустите AyuGram."
