if step_ask "fish config"; then
    link_dot fish
    info "$USER_HOME/.config/fish -> $REPO_ROOT/dots/fish"

    # Secrets are deliberately not in the repo.
    if [[ ! -f $REPO_ROOT/dots/fish/conf.d/secrets.fish ]]; then
        info "no secrets.fish — copy conf.d/secrets.fish.example if you need API keys"
        TODO+=("create ~/.config/fish/conf.d/secrets.fish from the .example (gitignored)")
    fi

    # fish_variables references fisher; the plugin manager itself is not a
    # pacman package and installs from inside fish.
    TODO+=("optional: install fisher — curl -sL https://git.io/fisher | source && fisher update")
else
    warn "fish keeps its default config; the prompt and abbreviations are not installed"
    TODO+=("link the shell config: ln -s $REPO_ROOT/dots/fish ~/.config/fish")
fi
