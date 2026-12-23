step()  { printf '\n\033[1;34m==>\033[0m \033[1m%s\033[0m\n' "$*"; }
info()  { printf '    %s\n' "$*"; }
warn()  { printf '\033[1;33m  ! %s\033[0m\n' "$*"; }
as_user() { sudo -u "$USER_NAME" HOME="$USER_HOME" "$@"; }

# "none", or what kind of VM this is.
#
# Not $(systemd-detect-virt || echo none): on bare metal the command prints
# "none" AND exits 1, so the fallback fires too and the substitution comes out
# as "none\nnone" — which is not equal to "none" and reads as "this is a VM".
# That is how the greeter used to end up on software rendering on real hardware.
detect_virt() {
    local v
    v=$(systemd-detect-virt 2>/dev/null) || true
    echo "${v:-none}"
}

# Announce a step and ask whether to run it. Returns 0 to proceed.
#
#   step_ask "Official packages" || { info "skipped"; ...; }
#
# Non-interactive runs must never hang here: this script runs under sudo and a
# `read` with no tty returns immediately with an empty reply, which would read
# as "no" and silently install nothing. So no tty means yes, same as --yes.
step_ask() {
    local title=$1 reply
    step "$title"
    if (( ASSUME_YES )); then return 0; fi
    if [[ ! -t 0 ]]; then return 0; fi
    read -rp "    run this step? [Y/n] " reply
    case ${reply,,} in
        n|no) return 1 ;;
        *)    return 0 ;;
    esac
}

# Back up real directories before linking a configuration.
link_dot() {
    local name=$1 dst="${2:-$USER_HOME/.config/$1}"
    as_user mkdir -p "$(dirname "$dst")"
    if [[ -e $dst && ! -L $dst ]]; then
        local backup="$dst.bak.$(date +%Y%m%d%H%M%S)"
        warn "$dst exists — moving it to $backup"
        as_user mv "$dst" "$backup"
    elif [[ -L $dst ]]; then
        as_user rm -f "$dst"
    fi
    as_user ln -s "$REPO_ROOT/dots/$name" "$dst"
}

link_cli() {
    local dst="$USER_HOME/.local/bin/dotfiles"
    if [[ $dst -ef $REPO_ROOT/dotfiles ]]; then return 0; fi
    if [[ -e $dst || -L $dst ]]; then
        warn "$dst already exists, leaving it untouched"
        return 0
    fi
    as_user mkdir -p "$USER_HOME/.local/bin"
    as_user ln -sT "$REPO_ROOT/dotfiles" "$dst"
}

# These units are installed in the target home before the first login.
enable_local_unit() {
    local unit=$1 dir="$USER_HOME/.config/systemd/user" wants="$USER_HOME/.config/systemd/user/$2.wants"
    [[ -f $dir/$unit ]] || return 1
    as_user mkdir -p "$wants" || return 1
    [[ $wants/$unit -ef $dir/$unit ]] || as_user ln -sT "../$unit" "$wants/$unit"
}
