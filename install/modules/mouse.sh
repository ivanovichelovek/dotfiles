# ─── mouse ──────────────────────────────────────────────────────────────────
# Forward side button held = Super, for one-handed window moves in stacking
# mode. Copied, not linked: keyd runs as root and reads /etc/keyd only.
if step_ask "Mouse forward button as Mod (keyd)"; then
    install -Dm644 "$REPO_ROOT/share/keyd/mouse-forward-mod.conf" \
                   /etc/keyd/mouse-forward-mod.conf
    if systemctl enable keyd.service 2>/dev/null; then
        info "keyd enabled — /etc/keyd/mouse-forward-mod.conf"
    else
        warn "could not enable keyd.service — not installed?"
        TODO+=("pacman -S keyd && systemctl enable --now keyd.service")
    fi
fi
