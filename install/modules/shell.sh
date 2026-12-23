# ─── shell ──────────────────────────────────────────────────────────────────
CURRENT_SHELL=$(getent passwd "$USER_NAME" | cut -d: -f7)
if [[ $CURRENT_SHELL == /usr/bin/fish ]]; then
    step "Login shell"
    info "already fish"
    DID_CHANGE_SHELL=1
elif step_ask "Login shell ($CURRENT_SHELL -> fish)"; then
    # chsh fails if fish is not installed, which is exactly what happens after a
    # partial package step — and an unguarded failure here would abort the run
    # one step after it promised to carry on.
    if [[ ! -x /usr/bin/fish ]]; then
        warn "/usr/bin/fish not installed — leaving the shell as $CURRENT_SHELL"
        TODO+=("install fish, then: chsh -s /usr/bin/fish $USER_NAME")
    elif chsh -s /usr/bin/fish "$USER_NAME"; then
        DID_CHANGE_SHELL=1
        info "$CURRENT_SHELL -> /usr/bin/fish"
    else
        warn "chsh failed — shell left as $CURRENT_SHELL"
        TODO+=("chsh -s /usr/bin/fish $USER_NAME")
    fi
else
    info "left as $CURRENT_SHELL"
    TODO+=("dots/fish is installed but unused until: chsh -s /usr/bin/fish $USER_NAME")
fi
