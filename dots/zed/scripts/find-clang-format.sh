#!/usr/bin/env bash
# Ищет scripts/.clang-format вверх по дереву от каталога файла, иначе — фолбэк.
set -uo pipefail

file="$1"
dir="$(dirname "$file")"
fallback="$HOME/.config/zed/scripts/.clang-format"

for _ in $(seq 1 10); do
  candidate="$dir/scripts/.clang-format"
  if [ -f "$candidate" ]; then
    style="$candidate"
    break
  fi
  up="$(dirname "$dir")"
  [ "$up" = "$dir" ] && break
  dir="$up"
done

style="${style:-$fallback}"
if [ ! -f "$style" ]; then
  echo "scripts/.clang-format not found"
  exit 1
fi

clang-format --style="file:$style" -i "$file"
echo "Formatted: $file"
