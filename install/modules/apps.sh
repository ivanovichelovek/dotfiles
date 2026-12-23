if step_ask "app configs"; then
    # Both are copied, not symlinked: the apps rewrite these files themselves.
    # Honor existing settings, including local wallpaper choices.

    # noctalia keeps its state here, not in ~/.config/noctalia (which stays
    # empty unless you add user overrides).
    # `cp -n` exits 0 whether or not it copied, so test first rather than
    # reporting from its status.
    as_user mkdir -p "$USER_HOME/.local/state/noctalia"
    NOCTALIA_SETTINGS="$USER_HOME/.local/state/noctalia/settings.toml"
    if [[ -f $NOCTALIA_SETTINGS ]]; then
        info "noctalia settings already present — left alone"
    else
        as_user "$SCRIPT_DIR/render.py" "$REPO_ROOT/dots/noctalia/settings.toml" "$NOCTALIA_SETTINGS"
        info "noctalia settings seeded"
    fi

    # The launcher overrides (a "Run: …" row and an arithmetic row in the
    # unprefixed search) are a symlink, not a copy: noctalia rewrites
    # ~/.local/state/noctalia/settings.toml itself, but ~/.config/noctalia
    # is the user-override directory and it leaves those files alone.
    # mkdir because the only other step that creates this directory is the
    # telegram one, and that is its own question the user can decline.
    as_user mkdir -p "$USER_HOME/.config/noctalia"
    as_user ln -sfn "$REPO_ROOT/dots/noctalia/launcher.toml" \
                    "$USER_HOME/.config/noctalia/launcher.toml"
    info "$USER_HOME/.config/noctalia/launcher.toml -> $REPO_ROOT/dots/noctalia/launcher.toml"
    # Same override directory: the bar's left lane gains the focused window.
    as_user ln -sfn "$REPO_ROOT/dots/noctalia/bar.toml" \
                    "$USER_HOME/.config/noctalia/bar.toml"
    info "$USER_HOME/.config/noctalia/bar.toml -> $REPO_ROOT/dots/noctalia/bar.toml"

    as_user "$SCRIPT_DIR/plugin-source.py" --repair ||
        TODO+=("check Noctalia plugins with ./doctor.sh")

    if [[ -x /opt/happ/bin/Happ ]]; then
        as_user "$SCRIPT_DIR/happ.sh"
    fi

    # Happ: the sing-box config and the routing rules only. subs.db holds the
    # server subscriptions — credentials — and is gitignored, so it has to be
    # re-added by hand from the app.
    as_user mkdir -p "$USER_HOME/.config/Happ"
    for j in "$REPO_ROOT"/dots/happ/*.json; do
        if [[ -f "$USER_HOME/.config/Happ/$(basename "$j")" ]]; then
            info "Happ/$(basename "$j") already present — left alone"
        else
            as_user "$SCRIPT_DIR/render.py" "$j" "$USER_HOME/.config/Happ/${j##*/}"
            info "Happ/$(basename "$j") copied"
        fi
    done
    TODO+=("re-add your Happ subscriptions — subs.db is not in the repo")

    # Qt theming. Copied for the same reason as the two above: the apps
    # rewrite these files themselves. See dots/qt/README.md.
    for d in "$REPO_ROOT"/dots/qt/*rc; do
        [[ -f $d ]] || continue
        if [[ -f "$USER_HOME/.config/$(basename "$d")" ]]; then
            info "$(basename "$d") already present — left alone"
        else
            as_user cp "$d" "$USER_HOME/.config/"
            info "$(basename "$d") copied"
        fi
    done
    # Kvantum's own directory. Note the style actually in use is Darkly
    # (QT_STYLE_OVERRIDE); this only matters if you switch to Kvantum.
    if [[ -f "$USER_HOME/.config/Kvantum/kvantum.kvconfig" ]]; then
        info "kvantum.kvconfig already present — left alone"
    else
        as_user mkdir -p "$USER_HOME/.config/Kvantum"
        as_user cp "$REPO_ROOT/dots/qt/Kvantum/kvantum.kvconfig" \
                   "$USER_HOME/.config/Kvantum/"
        info "kvantum.kvconfig copied"
    fi
else
    warn "noctalia and Happ start unconfigured; noctalia picks its own wallpaper"
    TODO+=("seed the app configs by re-running this step")
fi
