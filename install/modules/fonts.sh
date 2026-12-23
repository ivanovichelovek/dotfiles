load_packages fonts font_packages
if step_ask "Fonts (${#font_packages[@]} packages and CustomTkinter icons)"; then
    if (( ${#font_packages[@]} )); then
        pacman -S --needed --noconfirm "${font_packages[@]}"
    fi
    install_shapes_font
fi
