#!/usr/bin/env bash
set -uo pipefail
cd "$(dirname "$0")" || exit 1
(( EUID != 0 )) || exit 2
source ./install/lib/checks.sh
(( $# <= 1 )) || exit 2
if (( $# )) && [[ $1 != -* ]]; then
    check_component "$1"
    exit $?
fi
mode=${1:---check}
case $mode in --check|--repair|--links) ;; *) echo 'Использование ./doctor.sh [--check|--links|--repair]'; exit 2 ;; esac
failed=0
problem() { echo "⚠ $*" >&2; failed=1; }
for path in "$HOME/.local/bin/vimeworld-launcher" /usr/bin/bookshelf; do
    [[ -L $path && ! -e $path ]] || continue
    if [[ $mode != --check ]]; then
        if [[ $path == /usr/bin/* ]]; then
            if ! pacman -Qo "$path" >/dev/null 2>&1; then
                sudo sh -c 'if test -L /usr/bin/bookshelf && ! test -e /usr/bin/bookshelf; then unlink /usr/bin/bookshelf; fi'
            fi
        else
            backup=$HOME/.local/share/dotfiles/backups
            mkdir -p "$backup" && dir=$(mktemp -d "$backup/links-XXXXXXXX") &&
                mv -- "$path" "$dir/" && echo "Ссылка перенесена в $dir"
        fi
    fi
    if [[ -L $path && ! -e $path ]]; then problem "Битая ссылка $path"; fi
done
[[ $mode == --links ]] && exit "$failed"
if [[ -x /opt/happ/bin/Happ ]] || pacman -Q happ-desktop-bin >/dev/null 2>&1; then
    if [[ $mode == --repair && -x /opt/happ/bin/Happ ]] && ! check_happ_launchers 2>/dev/null; then
        ./install/happ.sh || problem 'Не удалось восстановить ярлыки Happ'
    fi
    check_happ || problem 'Проверьте установку Happ'
fi
args=()
[[ $mode == --repair ]] && args+=(--repair)
./install/plugin-source.py "${args[@]}" || problem 'Проверьте источник Noctalia'
if ! niri --version >/dev/null 2>&1; then
    if [[ $mode == --repair ]]; then ./update.sh niri || problem 'Не удалось восстановить Niri'; fi
fi
if check_niri; then
    if [[ $mode == --repair ]] && systemctl --user is-enabled --quiet activitywatch-niri.service; then
        systemctl --user restart activitywatch-niri.service || problem 'Не удалось перезапустить ActivityWatch'
    fi
else
    problem 'Не выходите из сеанса до восстановления Niri'
fi
if pacman -Q ayugram-desktop-glass >/dev/null 2>&1; then
    status=0
    check_ayugram || status=$?
    case $status in
        0|3) ;;
        1)
            if [[ $mode == --repair ]]; then
                ./update.sh ayugram --repair || problem 'Не удалось восстановить AyuGram'
            else
                problem 'Нужна пересборка AyuGram'
            fi ;;
        *) problem 'Не удалось проверить библиотеки AyuGram' ;;
    esac
fi
sync_unit=archlinux-keyring-wkd-sync.service
if [[ $mode == --repair ]] && systemctl is-failed --quiet "$sync_unit"; then
    sudo systemctl reset-failed "$sync_unit" && sudo systemctl start "$sync_unit" || problem "$sync_unit"
fi
for scope in --system --user; do
    if rows=$(systemctl "$scope" --failed --no-legend --no-pager --plain); then
        if [[ -n $rows ]]; then problem "$scope"; echo "$rows"; fi
    else
        problem "Нет доступа к systemd $scope"
    fi
done
if systemctl is-failed --quiet game-break.service; then
    problem 'Проверьте журнал вручную командой journalctl -u game-break.service -n 40'
fi
if systemctl --user is-enabled --quiet activitywatch-niri.service; then
    systemctl --user is-active --quiet activitywatch-niri.service || problem 'ActivityWatch Niri не активен'
fi
if (( ! failed )); then echo 'Проверки пройдены'; fi
exit "$failed"
