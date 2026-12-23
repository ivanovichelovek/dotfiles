# CustomTkinter 5.2.2 ships this icon font alongside older copies of Roboto.
install_shapes_font() {
    local name=CustomTkinter_shapes_font.otf
    local dir="$USER_HOME/.local/share/fonts"
    local src="$REPO_ROOT/share/fonts/customtkinter/$name"
    local path
    for path in "$USER_HOME/.fonts/$name" "$dir/$name"; do
        if [[ -e $path || -L $path ]]; then
            if ! as_user cmp -s "$src" "$path"; then
                warn "Keeping existing font: $path"
            fi
            return 0
        fi
    done
    as_user install -Dm644 "$src" "$dir/$name" || return 1
    as_user fc-cache "$dir"
}
