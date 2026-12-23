# ─── AyuGram (glass) ────────────────────────────────────────────────────────
# Build the checked-in recipe as the desktop user, without fetching AUR changes.
if step_ask "AyuGram, glass build (pkgs/ayugram-glass — a long compile)"; then
    AYU_DIR="$REPO_ROOT/pkgs/ayugram-glass"
    if ! AYU_INFO=$(cd "$AYU_DIR" && as_user env BUILDDIR="$AYU_DIR" makepkg --printsrcinfo); then
        warn "could not read AyuGram package metadata"
        TODO+=("$AYU_DIR/update.sh")
    else
        mapfile -t AYU_DEPS < <(awk '$1 == "depends" || $1 == "makedepends" {print $3}' <<< "$AYU_INFO")
        source "$SCRIPT_DIR/lib/ayugram-deps.sh"
        if ! install_ayugram_deps "${AYU_DEPS[@]}"; then
            warn "AyuGram build dependencies did not install"
            TODO+=("$AYU_DIR/update.sh")
        elif ! as_user "$AYU_DIR/update.sh" --build-local; then
            warn "AyuGram failed to build"
            TODO+=("$AYU_DIR/update.sh")
        elif ! AYU_PKG=$(cd "$AYU_DIR" && as_user env BUILDDIR="$AYU_DIR" makepkg --packagelist) ||
                ! pacman -U --noconfirm "$AYU_DIR/packages/${AYU_PKG##*/}"; then
            warn "could not install the AyuGram package"
        else
            # tg:// and tonsite:// links open in it.
            as_user xdg-mime default com.ayugram.desktop.desktop \
                x-scheme-handler/tg x-scheme-handler/tonsite || true
        fi
    fi
else
    warn "skipped — no Telegram client installed"
    TODO+=("$REPO_ROOT/pkgs/ayugram-glass/update.sh")
fi
