#!/bin/sh
# Сборка и запуск текущего файла с Google Test.
# Usage: gtest-run.sh <file.cpp>
set -e
src="$1"
if [ -z "$src" ]; then
  echo "gtest-run: no file passed" >&2
  exit 1
fi
dir=$(dirname "$src")
stem=$(basename "$src" .cpp)
cd "$dir"
clang++ -o "$stem" "$src" -std=c++23 -O0 -g -lgtest -lgtest_main -lpthread
exec "./$stem"
