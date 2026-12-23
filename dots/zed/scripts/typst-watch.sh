#!/usr/bin/env bash
# Typst watch + zathura preview for the "Typst: Watch (zathura)" Zed task.
# Kept as a script (not inline task args) because Zed runs task commands
# through the user's login shell (fish), which chokes on bash syntax like
# `wpid=$!` if it ever leaks into fish parsing.
set -u

root="$1"
file="$2"
pdf="$3"

typst watch --root "$root" "$file" "$pdf" &
wpid=$!

while [ ! -f "$pdf" ]; do
    sleep 0.2
done

zathura "$pdf" &
wait "$wpid"
