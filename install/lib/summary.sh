# ─── done ───────────────────────────────────────────────────────────────────
step "Done"

cat <<EOF

  Installed for: $USER_NAME
  niri config:   $( ((DID_LINK_CONFIG)) && echo "~/.config/niri -> $REPO_ROOT/dots/niri" || echo "NOT linked — step skipped")
  shell:         $( ((DID_CHANGE_SHELL)) && echo "fish" || echo "$CURRENT_SHELL — unchanged")
  greeter:       $([[ $SKIP_GREETER == 1 ]] && echo "none" || echo "$GREETER")

  Hardware — what was detected and what it got:
    CPU     $CPU_SUMMARY
    GPU     $GPU_SUMMARY${NVIDIA_SUMMARY:+
    NVIDIA  $NVIDIA_SUMMARY}
    audio   $AUDIO_SUMMARY
    panel   $PANEL_SUMMARY

  Override any of that by re-running with --cpu, --gpu or --audio.
  The panel scale lives in dots/niri/config.d/05-local-output.kdl — edit it freely.

  Workspaces and their apps (see dots/niri/config.d/90-user-extra.kdl):
    term   Ghostty
    web    zen
    chat   ayugram (pkgs/ayugram-glass)
    code   Zed
    music  Yandex Music (yamusic-rs)
    vpn    happ

EOF

if [[ ${#TODO[@]} -gt 0 ]]; then
    printf '\033[1;33m  Still to do by hand — nothing below was done for you:\033[0m\n'
    for t in "${TODO[@]}"; do printf '    - %s\n' "$t"; done
    echo
else
    printf '  Nothing left to do by hand.\n\n'
fi

cat <<'EOF'
  Verify app-ids once everything is running — window rules match on them:

    niri msg windows

  'happ' in particular is a guess: happ-desktop-bin ships no .desktop file.
  Fix the rule in dots/niri/config.d/90-user-extra.kdl if the real app-id differs.
EOF
