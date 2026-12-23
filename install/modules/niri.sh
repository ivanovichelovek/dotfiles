if step_ask "niri config"; then
    DID_LINK_CONFIG=1
    NIRI_CFG="$USER_HOME/.config/niri"
    as_user mkdir -p "$USER_HOME/.config/systemd/user"
    as_user mkdir -p "$USER_HOME/.config" "$USER_HOME/.local/bin"

    if [[ -e $NIRI_CFG && ! -L $NIRI_CFG ]]; then
        BACKUP="$NIRI_CFG.bak.$(date +%Y%m%d%H%M%S)"
        warn "$NIRI_CFG exists and is a real directory — moving it to $BACKUP"
        as_user mv "$NIRI_CFG" "$BACKUP"
    elif [[ -L $NIRI_CFG ]]; then
        info "replacing existing symlink"
        as_user rm -f "$NIRI_CFG"
    fi
    as_user ln -s "$REPO_ROOT/dots/niri" "$NIRI_CFG"
    info "$NIRI_CFG -> $REPO_ROOT/dots/niri"

    for s in lock-and-suspend niri-toggle-gaps niri-stack-toggle niri-pin-window niri-flip-screen focused-app-watch wlsunset-restart \
             noctalia-telegram-theme sync-greeter-wallpaper \
             unar-here fix-legacy-names filemanager1-dispatch; do
        as_user ln -sf "$REPO_ROOT/bin/$s" "$USER_HOME/.local/bin/$s"
    done
    info "helper scripts linked into ~/.local/bin"

    # random-wallpaper, from its own repository. Not asked about: the
    # binds, the login tick and the launcher entry all call it. `uv tool
    # install` gives it an isolated environment with its entry points in
    # ~/.local/bin; --force --reinstall-package so a rerun picks up new
    # commits instead of stopping at "already installed". /usr/bin then
    # links to that entry point because the Niri config
    # names /usr/bin/random-wallpaper, never a path under $HOME.
    #
    # An `if`, so a failed clone (no network) is a TODO, not the end of
    # the script under `set -e`, and never leaves a dangling link.
    if pacman -Q random-wallpaper >/dev/null 2>&1; then
        info "keeping the pacman-managed RandomWallpaper"
        HAVE_RANDOM_WALLPAPER=1
    elif as_user uv tool install --quiet --force --reinstall-package randomwallpaper \
            "git+$RANDOM_WALLPAPER_REPO"; then
        ln -sfn "$USER_HOME/.local/bin/random-wallpaper" /usr/bin/random-wallpaper
        info "random-wallpaper installed, /usr/bin/random-wallpaper -> ~/.local/bin"
        HAVE_RANDOM_WALLPAPER=1
    else
        warn "could not install random-wallpaper from $RANDOM_WALLPAPER_REPO"
        TODO+=("uv tool install git+$RANDOM_WALLPAPER_REPO && sudo ln -sfn ~/.local/bin/random-wallpaper /usr/bin/random-wallpaper && random-wallpaper --install-timer")
        HAVE_RANDOM_WALLPAPER=0
    fi

    # Route desktop reveal requests to Yazi in Ghostty.
    as_user mkdir -p "$USER_HOME/.local/share/dbus-1/services"
    as_user ln -sf "$REPO_ROOT/share/dbus-1/services/org.freedesktop.FileManager1.service" \
            "$USER_HOME/.local/share/dbus-1/services/org.freedesktop.FileManager1.service"
    info "FileManager1 D-Bus name routes to Yazi"

    # Default applications. Copied rather than linked: file managers and every
    # other app rewrites this file whenever you tick "set as default", and a
    # symlink would leave the repo permanently dirty. Its [Removed
    # Associations] section is what keeps nautilus from ever being offered.
    if [[ -f "$USER_HOME/.config/mimeapps.list" ]]; then
        info "mimeapps.list already present — left alone"
        TODO+=("compare ~/.config/mimeapps.list with share/mimeapps.list")
    else
        as_user cp "$REPO_ROOT/share/mimeapps.list" "$USER_HOME/.config/mimeapps.list"
        info "mimeapps.list copied"
    fi

    # XDG_MENU_PREFIX again, for D-Bus/systemd-activated services (kded6,
    # kiod6, xdg-desktop-portal-kde). 40-environment.kdl covers what niri
    # spawns and dots/fish covers terminals, but neither reaches these — and
    # any one of them rebuilding ksycoca without the prefix empties the
    # application index. See dots/niri/config.d/40-environment.kdl for what that costs.
    as_user mkdir -p "$USER_HOME/.config/environment.d"
    as_user ln -sf "$REPO_ROOT/share/environment.d/10-xdg-menu-prefix.conf" \
            "$USER_HOME/.config/environment.d/10-xdg-menu-prefix.conf"
    info "environment.d drop-in linked into ~/.config/environment.d"

    # Desktop entries, so the shell launcher can find random-wallpaper and
    # Zen. zen-install.sh links the same zen.desktop into /usr/share as
    # well, for the case where only that script is run; the user-level copy
    # wins, and both point at this file.
    as_user mkdir -p "$USER_HOME/.local/share/applications"
    for d in "$REPO_ROOT"/share/applications/*.desktop; do
        # The StayFree launcher requires the optional Niri bridge.
        [[ ${d##*/} == stayfree-desktop.desktop ]] && continue
        as_user ln -sf "$d" "$USER_HOME/.local/share/applications/$(basename "$d")"
    done
    as_user update-desktop-database "$USER_HOME/.local/share/applications" 2>/dev/null || true
    info "desktop entries linked into ~/.local/share/applications"

    # random-wallpaper's calendar rotation. The timer is what keeps the
    # season honest while the session is up; 50-startup.kdl spawns the same
    # --auto tick at login for the gap before its first run. Both are safe
    # together — a tick acts only when today's period differs from the one
    # already applied.
    #
    # The units are the app's own: --install-timer writes them. An older
    # run of this script linked this repo's copies in under the same names,
    # and the app writes through a symlink — so those links go first, or
    # the write would land back in the repo.
    #
    # The app enables the timer itself but ignores failure, and from a TTY
    # or under sudo there is no user bus to enable it on — hence the
    # explicit enable afterwards. Enabled, not started: the service wants
    # graphical-session.target.
    if [[ $HAVE_RANDOM_WALLPAPER == 1 ]]; then
        for u in random-wallpaper-auto.service random-wallpaper-auto.timer; do
            if [[ -L $USER_HOME/.config/systemd/user/$u ]]; then
                as_user rm -f "$USER_HOME/.config/systemd/user/$u"
            fi
        done
        as_user /usr/bin/random-wallpaper --install-timer >/dev/null 2>&1 || true
        enable_local_unit random-wallpaper-auto.timer timers.target \
            || TODO+=("random-wallpaper --install-timer (the timer is not enabled yet)")
        info "seasonal wallpaper timer installed into ~/.config/systemd/user"
    fi

    # The bar's focused_app widget (dots/noctalia/bar.toml) only renders
    # what this watcher writes; without it the widget stays empty.
    as_user ln -sf "$REPO_ROOT/share/systemd/user/focused-app-watch.service" \
                   "$USER_HOME/.config/systemd/user/focused-app-watch.service"
    enable_local_unit focused-app-watch.service graphical-session.target \
        || TODO+=("systemctl --user enable --now focused-app-watch.service")
    info "focused-app watcher linked into ~/.config/systemd/user"

    ICON_DIR="$USER_HOME/.local/share/icons/hicolor/scalable/apps"
    as_user mkdir -p "$ICON_DIR"
    for i in "$REPO_ROOT"/share/icons/hicolor/scalable/apps/*.svg; do
        as_user ln -sf "$i" "$ICON_DIR/$(basename "$i")"
    done
    as_user gtk-update-icon-cache -qtf "$USER_HOME/.local/share/icons/hicolor" 2>/dev/null || true
    info "app icons linked into ~/.local/share/icons"

    # Per-machine overrides. config.kdl includes this unconditionally and a
    # missing include is a hard parse error, so the empty copy has to exist
    # before anything validates the config.
    if [[ -f $REPO_ROOT/dots/niri/config.d/99-local.kdl ]]; then
        info "99-local.kdl already present — left alone"
    else
        as_user cp "$REPO_ROOT/dots/niri/config.d/99-local.kdl.example" \
                   "$REPO_ROOT/dots/niri/config.d/99-local.kdl"
        info "99-local.kdl created from the example (gitignored)"
    fi

    # Per-machine output config, same deal — and a separate file from
    # 99-local.kdl for a reason that is not cosmetic. niri keeps output
    # blocks in a list and looks them up with .iter().find(), so for a given
    # connector the FIRST block wins, which is the opposite of binds and
    # environment, where the last one does. 99-local.kdl is included last so
    # it can override those; an output block there would lose to the one in
    # 90-user-extra.kdl and be silently ignored. Hence a file included
    # first. (Checked against niri-config/src/output.rs for niri 26.04.)
    LOCAL_OUT=$REPO_ROOT/dots/niri/config.d/05-local-output.kdl
    if [[ -f $LOCAL_OUT ]]; then
        info "05-local-output.kdl already present — left alone"
    elif [[ -n $PANEL_SCALE && $PANEL_SCALE != 1 ]]; then
        # position is repeated here because the first block wins whole: this
        # one shadows the eDP block in 90-user-extra.kdl rather than adding
        # to it, so anything that block sets has to be restated.
        as_user tee "$LOCAL_OUT" >/dev/null <<EOF
// ─────────────────────────────────────────────────────────────────────────────
// 05 — Output config for this machine  (generated, gitignored)
// ─────────────────────────────────────────────────────────────────────────────
// Written by install/bootstrap.sh from the panel's EDID:
//   $PANEL_CONN — ${PANEL_PX_W}x${PANEL_PX_H} across ${PANEL_MM_W} mm = ${PANEL_DPI} dpi
//
// Included FIRST, not last: niri resolves an output by the first block that
// names it, so this has to come before 90-user-extra.kdl to win. That also
// means it replaces that block outright — position is restated below.
//
// Edit freely; bootstrap.sh will not touch this file once it exists.
// ─────────────────────────────────────────────────────────────────────────────

output "$PANEL_CONN" {
scale $PANEL_SCALE
position x=0 y=0
}
EOF
        info "05-local-output.kdl written — $PANEL_CONN at scale $PANEL_SCALE"
        # 90-user-extra.kdl puts DP-1 at x=1920, which only butts up against
        # the internal panel if that panel is 1920 logical px wide.
        if [[ -n $PANEL_LOGICAL_W && $PANEL_LOGICAL_W != 1920 ]]; then
            warn "external monitor positions assume a 1920-wide internal panel;"
            warn "this one is $PANEL_LOGICAL_W logical px at scale $PANEL_SCALE"
            TODO+=("if you use an external monitor, fix its position: dots/niri/config.d/90-user-extra.kdl puts DP-1 at x=1920 but $PANEL_CONN is $PANEL_LOGICAL_W logical px wide")
        fi
    else
        as_user cp "$REPO_ROOT/dots/niri/config.d/05-local-output.kdl.example" "$LOCAL_OUT"
        info "05-local-output.kdl created empty (scale 1 is right for this panel)"
    fi

    if command -v niri >/dev/null; then
        if as_user niri validate -c "$REPO_ROOT/dots/niri/config.kdl" >/dev/null 2>&1; then
            info "niri validate: config is valid"
        else
            warn "niri validate FAILED — run 'niri validate' and fix before logging in"
            TODO+=("fix niri config errors (niri validate)")
        fi
    fi

    as_user mkdir -p "$USER_HOME/Pictures/Wallpapers" "$USER_HOME/Pictures/Screenshots"
else
    warn "~/.config/niri not linked — niri will start on its own defaults"
    TODO+=("link the config: ln -s $REPO_ROOT/dots/niri ~/.config/niri (and bin/ into ~/.local/bin)")
fi
