# The 7.2.9 recipe still needs the static WebRTC library removed from extra.
install_archived_owt() (
    set -u
    local file=libtg_owt-1:r513.a9d098a-1-x86_64.pkg.tar.zst
    local url=https://archive.archlinux.org/packages/l/libtg_owt
    local sha=15ae2b26b4e8ec869dfb55e9f4ec8f685bb81bc2f01edf1067d7e7e4077a3144
    local dir ext
    dir=$(mktemp -d) || return 1
    trap 'rm -rf -- "$dir"' EXIT
    cd "$dir" || return 1
    echo "libtg_owt unavailable in sync databases, checking the signed Arch archive package"
    for ext in '' .sig; do
        if [[ -f /var/cache/pacman/pkg/$file$ext ]]; then
            cp "/var/cache/pacman/pkg/$file$ext" . || return 1
        else
            curl -q --proto '=https' -fsSL --retry 2 --max-time 180 -o "$file$ext" "$url/$file$ext" || return 1
        fi
    done
    echo "$sha  $file" | sha256sum -c - || return 1
    pacman-key --verify "$file.sig" "$file" || return 1
    pacman -U --asdeps --noconfirm "./$file"
)

install_ayugram_deps() {
    local dep archived=0
    local -a repo_deps=()
    for dep in "$@"; do
        if [[ $dep == libtg_owt ]] && ! pacman -Si "$dep" >/dev/null 2>&1; then
            if ! pacman -Q "$dep" >/dev/null 2>&1; then archived=1; fi
        else
            repo_deps+=("$dep")
        fi
    done
    if (( ${#repo_deps[@]} )); then
        pacman -S --needed --noconfirm "${repo_deps[@]}" || return 1
    fi
    if (( archived )); then install_archived_owt || return 1; fi
    return 0
}
