#!/usr/bin/env bash
# The default run is read-only. Never run this script as root.
set -euo pipefail
(( EUID != 0 )) || { echo 'Запустите от обычного пользователя.' >&2; exit 1; }
apply=0
scope=all
for arg in "$@"; do
    case $arg in
        --dry-run) apply=0 ;;
        --apply) apply=1 ;;
        --user) scope=user ;;
        --system) scope=system ;;
        *) echo 'Использование: ./cleanup.sh [--dry-run|--apply] [--user|--system]' >&2; exit 2 ;;
    esac
done
before=$(df -B1 --output=avail "$HOME" | tail -1)
if (( ! apply )); then echo 'Предпросмотр. Для удаления добавьте --apply.'; fi
busy() { pgrep -x "$1" >/dev/null; }
clear_cache() {
    local path=$1
    [[ -d $path && ! -L $path && $(realpath -- "$path") == "$path" && -O $path ]] || return 0
    du -sh -- "$path"
    if (( apply )); then
        find "$path" -xdev -depth -mindepth 1 -delete
    fi
}
if [[ $scope != system ]]; then
    if ! busy 'pip[0-9.]*'; then clear_cache "$HOME/.cache/pip"; fi
    if ! busy 'sccache|cargo|rustc|ninja|make'; then clear_cache "$HOME/.cache/sccache"; fi
    if ! busy 'npm.*|npx.*'; then clear_cache "$HOME/.npm/_cacache"; fi
    if ! busy 'makepkg|yay|paru|ninja|make'; then
        for path in "$HOME"/tmp/makepkg/*/{src,pkg}; do
            [[ -d $path && -z $(find "$path" -xdev -mtime -14 -print -quit) ]] || continue
            clear_cache "$path"
        done
    fi
fi
if [[ $scope != user ]]; then
    if [[ -e /var/lib/pacman/db.lck ]] || busy 'pacman|yay|paru|makepkg'; then
        echo 'Работает пакетный менеджер. Системная очистка отложена.' >&2
        exit 1
    fi
    echo 'Кэш pacman: оставить две последние версии каждого пакета.'
    journalctl --disk-usage
    echo 'Журнал: оставить до 500 МиБ архивов. Дампы старше 7 дней и загрузки .part старше 14 дней будут удалены.'
    if (( apply )); then
        if ! command -v paccache >/dev/null; then sudo pacman -S --needed pacman-contrib; fi
        sudo paccache -rk2
        sudo find /var/cache/pacman/pkg -maxdepth 1 -type f -name '*.part' -mtime +14 -delete
        sudo find /var/lib/systemd/coredump -maxdepth 1 -type f -name 'core.*' -mtime +7 -delete
        sudo journalctl --rotate --vacuum-size=500M
    elif command -v paccache >/dev/null; then
        paccache -dk2
    else
        echo 'Для очистки системных пакетов будет предложен pacman-contrib.'
    fi
fi
if (( apply )); then
    after=$(df -B1 --output=avail "$HOME" | tail -1)
    echo "Изменение свободного места на разделе HOME: $(numfmt --to=iec-i --suffix=B "$((after-before))")"
fi
