#!/usr/bin/env bash
# Run: Current file — компилирует/запускает текущий файл по языку.
# Аргументы: <язык Zed> <путь к файлу> <stem>
lang="$1" file="$2" stem="$3"
case "$lang" in
  C++)    clang++ -o "$stem" -std=c++23 "$file" && "./$stem" ;;
  C)      clang -o "$stem" "$file" && "./$stem" ;;
  Python) python3 "$file" ;;
  *)      echo "No run command for $lang"; exit 1 ;;
esac
