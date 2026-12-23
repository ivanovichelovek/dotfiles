link_cli
desktop_step() {
    if step_ask "$2"; then
        as_user "$SCRIPT_DIR/desktop-tools.sh" "$1" ||
            TODO+=("retry as $USER_NAME with ./install/desktop-tools.sh $1")
    fi
}
desktop_step zed "Zed settings, cph and asm-lsp"
desktop_step tools "zen-glass-mode and yt-download"
desktop_step syncthing "Enable Syncthing at login"
desktop_step downloads "Enable downloads-sorter (moves files in Downloads)"
if [[ -x /usr/bin/stayfree ]]; then
    desktop_step stayfree "Enable StayFree and its Niri bridge"
else
    info "StayFree not installed, skipping its launcher and services"
fi
desktop_step activitywatch "Enable local ActivityWatch (window titles, keyboard and mouse counts)"
