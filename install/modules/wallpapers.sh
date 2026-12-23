# ─── wallpapers ─────────────────────────────────────────────────────────────
# A step of its own, and deliberately not tied to anything else: the image set
# is ~83 MB and lives in a separate repository, so a clone of the config does
# not pay for it. random-wallpaper is installed by the config step and is
# independent of this one — it downloads its own images.
#
# Runs before the config block because the noctalia settings seeded there name a
# wallpaper by absolute path and fall back to noctalia's own if the file is
# missing. Fetch first, or that fallback fires every time.
if [[ $SKIP_WALLPAPERS == 1 ]]; then
    step "Wallpapers"
    info "skipped (--skip-wallpapers)"
elif step_ask "Wallpapers (~83 MB from niri-wallpapers)"; then
    as_user mkdir -p "$USER_HOME/Pictures/Wallpapers"
    WALL_SRC=""
    if [[ -d $REPO_ROOT/wallpapers ]]; then
        # Present already — the machine this repo was written on, or someone
        # dropped the images in by hand. Use them rather than going to network.
        WALL_SRC="$REPO_ROOT/wallpapers"
        info "using the local wallpapers/ directory"
    else
        TMP_WALL=$(as_user mktemp -d)
        # https rather than ssh: this runs on machines with no key yet, same
        # reason the LVim clone below uses it. --depth 1 because the history of
        # an image set is worth nothing to an installer.
        if as_user git clone --quiet --depth 1 "$WALLPAPER_REPO" "$TMP_WALL/repo"; then
            # Strip the repository's own files so only images get copied.
            as_user rm -rf "$TMP_WALL/repo/.git" "$TMP_WALL/repo/README.md"
            WALL_SRC="$TMP_WALL/repo"
        else
            warn "could not clone $WALLPAPER_REPO — no network, or it is not public"
            TODO+=("wallpapers: git clone --depth 1 $WALLPAPER_REPO, copy the images into ~/Pictures/Wallpapers")
        fi
    fi

    if [[ -n $WALL_SRC ]]; then
        # -n so a re-run never clobbers wallpapers added since the last install.
        as_user cp -rn "$WALL_SRC"/. "$USER_HOME/Pictures/Wallpapers/"
        info "$(find "$WALL_SRC" -type f | wc -l) wallpaper(s) -> ~/Pictures/Wallpapers"
    fi
    # Not `[[ … ]] && rm`: under `set -e` a false test there is the last command
    # of the branch and would exit the script.
    if [[ -n ${TMP_WALL:-} ]]; then rm -rf "$TMP_WALL"; fi
else
    info "skipped — noctalia falls back to the wallpaper it ships"
fi
