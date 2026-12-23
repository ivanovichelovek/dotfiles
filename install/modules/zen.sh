# ─── Zen ────────────────────────────────────────────────────────────────────
# Its own step, outside the AUR block on purpose: Zen no longer comes from the
# AUR, so --skip-aur must not skip it. The whole reason it is a tarball install
# is that zen-browser-bin ships an enterprise policy which disables the updater
# and puts a "managed by your organization" banner in Settings — see the header
# of install/zen-install.sh.
if step_ask "Zen Browser (upstream tarball -> /opt/zen)"; then
    # Runs as root, like the rest of this script, and is told which user ends up
    # owning /opt/zen — Zen's own updater writes into its install directory.
    if ! bash "$SCRIPT_DIR/zen-install.sh" --user "$USER_NAME"; then
        warn "Zen was not installed"
        TODO+=("install Zen: sudo $SCRIPT_DIR/zen-install.sh --user $USER_NAME")
    fi
else
    warn "skipped — Zen NOT installed; Super+W and the http/https defaults have"
    warn "nothing to open"
    TODO+=("install Zen: sudo $SCRIPT_DIR/zen-install.sh --user $USER_NAME")
fi
