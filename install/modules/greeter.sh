# ─── greeter ────────────────────────────────────────────────────────────────
if [[ $SKIP_GREETER == 1 || $GREETER == none ]]; then
    warn "no display manager — log in on tty1 and run 'niri' by hand"
elif ! step_ask "Greeter ($GREETER)"; then
    warn "skipped — no display manager will be installed or enabled"
    info "log in on tty1 and run 'niri'; dots/fish/auto-Niri.fish does that for you"
    TODO+=("optional: re-run with --greeter $GREETER to set up a display manager")
else

    case $GREETER in
    regreet)
        # greetd itself is a tiny daemon (~1-2 MB resident); the greeter process
        # only lives until you log in. cage is the one-window compositor it runs in.
        # Guarded like every other network-facing command here: this is the last
        # step of the install, and a failure to fetch a greeter is no reason to
        # swallow the summary and the TODO list.
        if ! install_group regreet; then
            warn "could not install greetd/regreet/cage"
            TODO+=("install the greeter: pacman -S greetd greetd-regreet cage")
            return 0
        fi
        # cage exits without this; see install/packages/arch.list.
        if [[ ! -x /usr/bin/Xwayland ]]; then
            warn "/usr/bin/Xwayland missing — cage will crash-loop"
            pacman -S --needed --noconfirm xorg-xwayland || \
                TODO+=("install xorg-xwayland, or the greeter will crash-loop")
        fi

        install -d -m 0755 /etc/greetd
        cat >/etc/greetd/config.toml <<'EOF'
[terminal]
vt = 1

[default_session]
command = "cage -s -- regreet"
user = "greeter"
EOF
        # regreet writes its state here; the package does not always create it.
        if getent passwd greeter >/dev/null; then
            install -d -o greeter -g greeter -m 0755 /var/cache/regreet /var/log/regreet
        else
            warn "user 'greeter' does not exist — greetd package may have failed"
            TODO+=("check that greetd created the 'greeter' user")
        fi

        # regreet points at a file it doesn't own but the desktop user does,
        # so bin/sync-greeter-wallpaper (wired as a Noctalia wallpaper_changed
        # hook) can keep it in sync with the desktop wallpaper without sudo.
        GREETER_WALL=/etc/greetd/wallpaper
        FALLBACK_WALL=/usr/share/noctalia/assets/noctalia-wallpaper.png
        CURRENT_WALL="$(as_user noctalia msg wallpaper-get 2>/dev/null | tail -n1)"
        SRC_WALL=$FALLBACK_WALL
        [[ -n $CURRENT_WALL && -f $CURRENT_WALL ]] && SRC_WALL=$CURRENT_WALL

        if [[ -f $SRC_WALL ]]; then
            install -o "$USER_NAME" -g "$USER_NAME" -m 0644 "$SRC_WALL" "$GREETER_WALL"
        fi

        {
            if [[ -f $GREETER_WALL ]]; then
                printf '[background]\npath = "%s"\nfit = "Cover"\n\n' "$GREETER_WALL"
            fi
            printf '[GTK]\napplication_prefer_dark_theme = true\ncursor_theme_name = "Adwaita"\n'
        } >/etc/greetd/regreet.toml

        if [[ -f $GREETER_WALL ]]; then
            info "wallpaper: $GREETER_WALL, kept in sync with the desktop by bin/sync-greeter-wallpaper"
        else
            warn "no wallpaper set — noctalia assets not found (installed with --skip-aur?)"
            TODO+=("set [background] path in /etc/greetd/regreet.toml")
        fi
        ;;
    tuigreet)
        if ! install_group tuigreet; then
            warn "could not install greetd/tuigreet"
            TODO+=("install the greeter: pacman -S greetd greetd-tuigreet")
            return 0
        fi
        install -d -m 0755 /etc/greetd
        cat >/etc/greetd/config.toml <<'EOF'
[terminal]
vt = 1

[default_session]
command = "tuigreet --time --remember --cmd niri"
user = "greeter"
EOF
        warn "tuigreet is text-only — no wallpaper"
        ;;
    noctalia)
        if ! install_group noctalia-greeter; then
            warn "Cannot install Noctalia greeter. Leaving the login configuration unchanged."
            exit 1
        fi
        install -d -m 0755 /etc/greetd
        cat >/etc/greetd/config.toml <<'EOF'
[terminal]
vt = 1

[default_session]
command = "/usr/bin/noctalia-greeter-session"
user = "greeter"
EOF
        # noctalia-greeter itself needs WAYLAND_DISPLAY already set and exits
        # immediately without it ("run via noctalia-greeter-session") — leaving
        # greetd holding a bare VT with no session, which reads as a gray
        # screen you can type into but that does nothing. -session is the
        # wrapper that starts the bundled wlroots compositor first.
        info "noctalia-greeter bundles its own wlroots compositor — no cage needed"

        # Layout half of the look (no logo, no scheme picker, straight to the
        # password). Wallpaper and palette come from the shell's greeter sync
        # ([shell.greeter_sync] auto_sync in dots/noctalia/settings.toml),
        # which runs pkexec on every wallpaper change — the polkit rule below
        # lets it do so without a password prompt each time. It only covers
        # `noctalia-greeter-apply-appearance --sync`, not the helper's other
        # modes. A Noctalia build from before ~5.1 still syncs the old way
        # (run0, always asks): update it if the prompt keeps coming back.
        if [[ -x /usr/bin/noctalia-greeter ]]; then
            greeter_config=$(mktemp)
            sed "s/^default = \"@USER@\"/default = \"$USER_NAME\"/" \
                "$REPO_ROOT/dots/noctalia-greeter/greeter.toml" >"$greeter_config"
            install -D -o greeter -g greeter -m 0644 "$greeter_config" \
                /var/lib/noctalia-greeter/greeter.toml
            rm -f "$greeter_config"
            noctalia-greeter passwordless-sync enable "$USER_NAME" || {
                warn "could not allow passwordless greeter sync"
                TODO+=("sudo noctalia-greeter passwordless-sync enable $USER_NAME")
            }
            TODO+=("after the first login: noctalia msg greeter-sync (wallpaper/colours onto the login screen)")
        fi
        ;;
    *)
        echo "unknown greeter: $GREETER" >&2; exit 1 ;;
    esac

    # Virtual GPUs (vmwgfx under VirtualBox/VMware, and qxl) cannot hand wlroots
    # a buffer for scanout with modifiers: cage dies with "Failed to get buffer
    # handle for plane 0: Invalid argument" and greetd restarts it forever.
    # Software rendering costs nothing on a login screen.
    VIRT=$(detect_virt)
    if [[ $VIRT != none && $GREETER != tuigreet ]]; then
        install -d -m 0755 /etc/systemd/system/greetd.service.d
        cat >/etc/systemd/system/greetd.service.d/10-virtual-gpu.conf <<'EOF'
# Written by install/bootstrap.sh because this machine is a VM.
# Delete this file on real hardware.
[Service]
Environment=WLR_RENDERER=pixman
Environment=WLR_DRM_NO_MODIFIERS=1
Environment=WLR_NO_HARDWARE_CURSORS=1
EOF
        info "$VIRT detected — greetd will use software rendering"
    fi

    systemctl enable greetd.service
    info "enabled greetd.service — disable it any time with: systemctl disable greetd"
fi
