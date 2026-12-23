function nvim
    # Give Neovim its own process and app-id for workspace routing.
    command ghostty --gtk-single-instance=false --class=local.terminal.nvim -e /usr/bin/nvim $argv >/dev/null 2>&1 &
    disown
end
