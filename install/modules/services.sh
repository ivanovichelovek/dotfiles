# ─── services ───────────────────────────────────────────────────────────────
if step_ask "Enable CUPS printing"; then
    systemctl enable cups.service || TODO+=("sudo systemctl enable cups.service")
fi

if step_ask "Services (NetworkManager, bluetooth)"; then
    # Never fatal. A missing unit here (packages step declined, or a base system
    # that ships something other than NetworkManager) used to kill the script on
    # its last step under `set -e`: the install had fully succeeded, and all the
    # user saw was an enable failure with the summary and TODO list never printed.
    for unit in NetworkManager.service bluetooth.service; do
        if systemctl enable "$unit" 2>/dev/null; then
            info "$unit enabled"
        else
            warn "could not enable $unit — not installed?"
            TODO+=("systemctl enable --now $unit")
        fi
    done
else
    warn "skipped — without NetworkManager there may be no network after reboot"
    TODO+=("systemctl enable --now NetworkManager.service bluetooth.service")
fi

as_user xdg-user-dirs-update || true
