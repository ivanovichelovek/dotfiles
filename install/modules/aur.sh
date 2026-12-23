if (( $# )); then
    AUR_PKGS=("$@")
else
    load_packages aur AUR_PKGS
fi
if (( ! ${#AUR_PKGS[@]} )); then info "No AUR packages selected"; return 0; fi
if [[ $SKIP_AUR == 1 ]]; then
    warn "AUR skipped: ${AUR_PKGS[*]}"
    TODO+=("install AUR packages later: yay -S ${AUR_PKGS[*]}")
elif ! step_ask "AUR packages (${AUR_PKGS[*]})"; then
    warn "Skipped: ${AUR_PKGS[*]}"
    TODO+=("install AUR packages later: yay -S ${AUR_PKGS[*]}")
else
    step "AUR helper (yay)"
    # NOTE: `command` is a shell builtin, so `sudo -u user command -v yay` always
    # fails. Check as root instead — /usr/bin is on root's PATH too.
    HAVE_YAY=0
    if command -v yay >/dev/null 2>&1; then
        info "yay already present"
        HAVE_YAY=1
    else
        # Every step here reaches the network, and none of it is worth aborting
        # the whole install over: aur.archlinux.org and the sources makepkg
        # fetches go down far more often than the Arch mirrors do, and this runs
        # right after the package step has already succeeded. Failing here used
        # to kill the run at the worst possible point — most of the work done,
        # no summary, no TODO list.
        BUILD_DIR=$(as_user mktemp -d)
        if ! as_user git clone --depth 1 https://aur.archlinux.org/yay-bin.git "$BUILD_DIR/yay-bin"; then
            warn "could not clone yay-bin from the AUR"
        # Build as the user (makepkg refuses to run as root), then install as
        # root ourselves. Using `makepkg -si` would make makepkg call `sudo
        # pacman` from inside a sudo session, which can block on a password
        # prompt if the timestamp expires during a long build.
        elif ! ( cd "$BUILD_DIR/yay-bin" && as_user makepkg -s --noconfirm ); then
            warn "yay-bin failed to build"
        elif ! pacman -U --noconfirm "$BUILD_DIR"/yay-bin/yay-bin-*.pkg.tar.*; then
            warn "could not install the yay-bin package"
        else
            HAVE_YAY=1
        fi
        rm -rf "$BUILD_DIR"
    fi

    if (( ! HAVE_YAY )); then
        warn "No AUR helper for ${AUR_PKGS[*]}"
        TODO+=("install yay, then: yay -S ${AUR_PKGS[*]}")
    else
        step "AUR packages"
        info "${AUR_PKGS[*]}"
        # --sudoloop keeps the sudo timestamp alive across long builds.
        # Replacing another Noctalia provider needs an interactive conflict prompt.
        yay_flags=(--needed --sudoloop --noconfirm)
        if [[ " ${AUR_PKGS[*]} " == *" noctalia-git "* ]] && pacman -Qq noctalia-github >/dev/null 2>&1 && [[ -t 0 ]] && (( ! ASSUME_YES )); then
            yay_flags=(--needed --sudoloop)
        fi
        as_user yay -S "${yay_flags[@]}" "${AUR_PKGS[@]}" || {
            warn "one or more AUR packages failed to build"
            TODO+=("re-run: yay -S ${AUR_PKGS[*]}")
        }
    fi
fi
