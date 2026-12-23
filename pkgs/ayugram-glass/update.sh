#!/usr/bin/env bash
set -euo pipefail
cd -- "$(dirname -- "$0")"
root=$PWD
case ${1:-} in
    --check|--cached-check|--check-libs|--repair|--build-local|'') ;;
    *) echo "Использование: ./update.sh [--check|--cached-check|--check-libs|--repair|--build-local]" >&2; exit 2 ;;
esac
mode=${1:-update}
if [[ $mode == --check-libs ]]; then
    exec "$root/check-libs.sh"
fi
exec 9>.update.lock
flock -n 9 || { echo "Обновление уже запущено" >&2; exit 1; }
installed=$(pacman -Q ayugram-desktop-glass 2>/dev/null || true)
broken=0
if [[ $mode == update || $mode == --repair ]]; then
    if [[ -n $installed ]]; then
        if "$root/check-libs.sh"; then
            echo "Библиотеки AyuGram в порядке."
        else
            status=$?
            if (( status != 1 )); then exit "$status"; fi
            broken=1
            echo "Обнаружена несовместимость библиотек AyuGram. Требуется пересборка." >&2
        fi
    fi
    if [[ $mode == --repair && $broken == 0 ]]; then exit 0; fi
fi
work=$(mktemp -d "$root/.update.XXXXXXXX")
trap 'rm -rf -- "$work"' EXIT
export BUILDDIR=$work PKGDEST=$work SRCDEST=$work TMPDIR=$work
verify_package() {
    bsdtar -xOf "$1" usr/bin/AyuGram > "$work/AyuGram"
    chmod +x "$work/AyuGram"
    "$root/check-libs.sh" "$work/AyuGram" || {
        echo "Собранный пакет не прошёл проверку библиотек. Установка отменена." >&2
        exit 1
    }
}

if [[ $mode != --build-local && $mode != --repair ]]; then
    repo=${XDG_CACHE_HOME:-$HOME/.cache}/ayugram-glass/aur.git
    aur() { git --git-dir="$repo" "$@"; }
    if [[ $mode != --cached-check ]]; then
        git init --bare -q "$repo"
        if ! aur -c http.version=HTTP/1.1 fetch https://aur.archlinux.org/ayugram-desktop.git refs/heads/master:refs/heads/master; then
            if (( ! broken )); then exit 1; fi
            echo "AUR недоступен. Восстанавливаю установленную версию по локальному рецепту." >&2
            mode=--repair
        fi
    fi
fi
cp -r patches PKGBUILD "$work/"
cd "$work"
if [[ -d ${AYUGRAM_CACHE:-$root} ]]; then
    for archive in "${AYUGRAM_CACHE:-$root}"/{AyuGram-*,td-*}.tar.gz; do
        [[ ! -f $archive ]] || cp -- "$archive" .
    done
fi
if [[ $mode == --build-local ]]; then
    makepkg -f --noconfirm
    package=$(makepkg --packagelist)
    [[ $package == "$work"/ayugram-desktop-glass-*.pkg.tar.zst && $package != *$'\n'* ]]
    verify_package "$package"
    mkdir -p "$root/packages"
    mv -- "$package" "$root/packages/"
    exit 0
fi
if [[ $mode != --repair ]]; then
    base=$(cat "$root/aur-base")
    target=$(aur rev-parse refs/heads/master)
    aur merge-base --is-ancestor "$base" "$target"
    aur show "$base:PKGBUILD" > base
    aur show "$target:PKGBUILD" > new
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
    grep -Fq 'options=(!debug !lto)' PKGBUILD
    grep -Fq '"$startdir"/patches/*.patch' PKGBUILD
    if [[ $mode == update && $base != "$target" ]]; then
        read -rp 'Продолжить с этим рецептом AUR? [y/N] ' answer
        [[ $answer == [yY] ]] || exit 1
    fi
fi
makepkg --printsrcinfo > .SRCINFO
package=$(makepkg --packagelist)
[[ $package == "$work"/ayugram-desktop-glass-*.pkg.tar.zst && $package != *$'\n'* ]]
echo "Пакет: ${package##*/}"
if [[ $mode == --check || $mode == --cached-check ]]; then
    makepkg --nodeps --nobuild
    exit 0
fi
store=$root/packages
mkdir -p "$store"
if [[ -n $installed ]]; then
    current=$store/ayugram-desktop-glass-${installed#* }-$(uname -m).pkg.tar.zst
    if [[ ${package##*/} == "${current##*/}" ]]; then
        if (( ! broken )); then
            echo "Эта версия уже установлена."
            exit 0
        fi
        echo "Пересобираю ту же версию с текущими библиотеками."
    elif [[ $mode == --repair ]]; then
        echo "Локальный рецепт не совпадает с установленной версией. Запустите ./update.sh ayugram из корня dotfiles." >&2
        exit 1
    fi
    if ! bsdtar -xOf "$current" usr/bin/AyuGram | cmp - /usr/bin/AyuGram; then
        echo "Нет точной копии установленного пакета в $store. Установка отменена." >&2
        exit 1
    fi
fi
makepkg --syncdeps
pacman -Qp "$package"
verify_package "$package"
sudo pacman -U "$package"
if [[ ${current:-} == "$store/${package##*/}" ]]; then
    mkdir -p "$store/previous"
    mv -- "$current" "$store/previous/"
fi
mv -- "$package" "$store/"
if [[ $mode != --repair ]]; then
    cp PKGBUILD .SRCINFO "$root/"
    printf '%s\n' "$target" > "$root/aur-base"
fi
"$root/check-libs.sh" || {
    echo "Проверка установленного AyuGram не прошла. Проверьте зависимости выше." >&2
    exit 1
}
for old in "$store"/ayugram-desktop-glass-*.pkg.tar.zst "$store"/previous/ayugram-desktop-glass-*.pkg.tar.zst; do
    [[ -f $old ]] || continue
    if [[ ${current:-} == "$store/${package##*/}" && $old == "$store/previous/${package##*/}" ]]; then continue; fi
    [[ $old == "${current:-}" || $old == "$store/${package##*/}" ]] || rm -- "$old"
done
echo "Готово. Перезапустите AyuGram."
