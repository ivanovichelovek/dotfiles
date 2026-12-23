load_packages fonts font_packages
if (( ! ${#font_packages[@]} )); then
    info "No fonts selected"
elif step_ask "Fonts (${#font_packages[@]} packages)"; then
    pacman -S --needed --noconfirm "${font_packages[@]}"
fi
