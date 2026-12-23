if step_ask "Yandex Music (SpolzerMod/yamusic-rs)"; then
    MUSIC_DIR="$REPO_ROOT/pkgs/yamusic-rs"
    if MUSIC_INFO=$(cd "$MUSIC_DIR" && as_user env BUILDDIR="$MUSIC_DIR" makepkg --printsrcinfo); then
        mapfile -t MUSIC_DEPS < <(awk '$1 == "depends" {print $3}' <<< "$MUSIC_INFO")
        if ! pacman -S --needed --noconfirm "${MUSIC_DEPS[@]}" ||
           ! as_user "$MUSIC_DIR/update.sh" --build-local ||
           ! pacman -U --needed --noconfirm "$MUSIC_DIR/packages/current.pkg.tar.zst"; then
            warn "Yandex Music installation failed"
            TODO+=("$REPO_ROOT/update.sh music")
        fi
    else
        TODO+=("$REPO_ROOT/update.sh music")
    fi
fi
