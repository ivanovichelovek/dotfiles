# Commands to run in interactive sessions can go here
if status is-interactive
    # No greeting
    set fish_greeting

    # Use starship
    function starship_transient_prompt_func
        starship module character
    end
    if test "$TERM" != linux
        starship init fish | source
        enable_transience
    end

    # Ghostty reloads the Noctalia palette when it changes.

    # Aliases
    # Clear both the screen and scrollback
    alias clear "printf '\033[2J\033[3J\033[1;1H'"
    alias celar "printf '\033[2J\033[3J\033[1;1H'"
    alias claer "printf '\033[2J\033[3J\033[1;1H'"
    alias pamcan pacman
    if test "$TERM" != linux
        # --icons takes an optional WHEN value, so it must be written with "="
        # — bare `--icons` swallows the next argument (`ls Documents/` would
        # try to parse "Documents/" as the WHEN and error out).
        alias ls 'eza --icons=auto'
    end
end

# Secrets (API keys, tokens) live in a file that is NOT tracked by git.
# See conf.d/secrets.fish.example — copy it to ~/.config/fish/conf.d/secrets.fish
# and fill it in. Never put a key in this file: it is committed and pushed.
if test -f ~/.config/fish/conf.d/secrets.fish
    source ~/.config/fish/conf.d/secrets.fish
end

set -gx EDITOR "zeditor --wait"
set -gx VISUAL "zeditor --wait"

# Use fd to generate candidates for fzf
set -gx FZF_DEFAULT_COMMAND 'fd --hidden --strip-cwd-prefix --exclude .git'
set -gx FZF_CTRL_T_COMMAND "$FZF_DEFAULT_COMMAND"
set -gx FZF_ALT_C_COMMAND 'fd --type d --hidden --strip-cwd-prefix --exclude .git'

# Enable fzf key bindings in interactive shells
if status is-interactive; and type -q fzf
    fzf --fish | source
end

if status is-interactive; and test -r ~/.local/share/fzf-git.sh/fzf-git.fish
    source ~/.local/share/fzf-git.sh/fzf-git.fish
end

set -gx FZF_CTRL_T_OPTS "--preview 'bat -n --color=always --line-range :500 {}'"
set -gx FZF_ALT_C_OPTS "--preview 'eza --tree --color=always {} | head -200'"

# TheFuck aliases
if status is-interactive; and type -q thefuck
    thefuck --alias | source
    thefuck --alias fk | source
end

if status is-interactive
    zoxide init fish | source
end
