if step_ask "Yazi config and folder-priority plugin"; then
    link_dot yazi
fi
if step_ask "Ghostty config"; then
    GHOST="$USER_HOME/.config/ghostty"
    as_user mkdir -p "$GHOST/themes"
    if [[ -f $GHOST/config.ghostty && ! -L $GHOST/config.ghostty ]]; then
        as_user mv "$GHOST/config.ghostty" "$GHOST/config.ghostty.bak.$(date +%s)"
    fi
    as_user ln -sfn "$REPO_ROOT/dots/ghostty/config.ghostty" "$GHOST/config.ghostty"
    if [[ ! -e $GHOST/themes/noctalia ]]; then
        as_user cp "$REPO_ROOT/dots/ghostty/themes/noctalia" "$GHOST/themes/noctalia"
    fi
fi

if step_ask "telegram palette template"; then
    # The template noctalia-telegram-theme renders. It is config, not generated
    # output, so the directory is symlinked into the repo like config.ghostty is;
    # the script writes its rendered copy to a temp dir, never here.
    TG_TEMPLATE_DIR="$USER_HOME/.config/noctalia/telegram"
    as_user mkdir -p "$USER_HOME/.config/noctalia"
    if [[ -e $TG_TEMPLATE_DIR && ! -L $TG_TEMPLATE_DIR ]]; then
        as_user mv "$TG_TEMPLATE_DIR" "$TG_TEMPLATE_DIR.bak.$(date +%Y%m%d%H%M%S)"
    fi
    as_user ln -sfn "$REPO_ROOT/dots/telegram" "$TG_TEMPLATE_DIR"
    info "$TG_TEMPLATE_DIR -> $REPO_ROOT/dots/telegram"
    # The theme file itself cannot be applied from outside Telegram.
    TODO+=("AyuGram: Settings -> Chat Settings -> Themes -> ... -> Open theme file, pick ~/.config/telegram-desktop/themes/noctalia-clear.tdesktop-theme (glass; noctalia.tdesktop-theme is the opaque one)")
else
    warn "Telegram will not follow the wallpaper — the palette template is not linked"
    TODO+=("link the template: ln -s $REPO_ROOT/dots/telegram ~/.config/noctalia/telegram")
fi
