# Optional even in unattended mode.
step "Optional editor: Neovim + LVim"
if (( ! WITH_NVIM && ! ASSUME_YES )) && [[ -t 0 ]]; then
    read -rp "    Install Neovim? [y/N] " reply || reply=""
    case ${reply,,} in y|yes) WITH_NVIM=1 ;; esac
fi
if (( WITH_NVIM )); then
    if ! install_group neovim; then
        WITH_NVIM=0
        TODO+=("install Neovim: pacman -S neovim")
    fi
fi

if (( ! SKIP_LINK )); then

    if (( WITH_NVIM )); then
        NVIM_CFG="$USER_HOME/.config/nvim"
        if [[ -e $NVIM_CFG ]]; then
            info "$NVIM_CFG already exists — left alone"
        elif as_user git clone --quiet https://github.com/ivanovichelovek/LVim.git "$NVIM_CFG"; then
            info "cloned LVim into $NVIM_CFG"
            # Cloned over https so it works before any SSH key exists; switch the
            # remote to ssh so pushing works once the key is in place.
            as_user git -C "$NVIM_CFG" remote set-url origin \
                git@github.com:ivanovichelovek/LVim.git
            as_user git -C "$NVIM_CFG" remote add upstream \
                https://github.com/LazyVim/LazyVim.git 2>/dev/null || true
            TODO+=("first 'nvim' run installs plugins — needs network, takes a minute")
        else
            warn "could not clone LVim"
            TODO+=("clone https://github.com/ivanovichelovek/LVim.git into ~/.config/nvim")
        fi
    fi
fi
