#!/usr/bin/env bash
# C / C++ / GAS (.s, .S) / NASM (.asm), x86-64.
#
# ~/.cache/zed-ll/current — симлинк на последний собранный бинарник
# (на него смотрит ~/.config/zed/debug.json).
#
# Использование: lowlevel.sh <действие> <файл> [аргументы]
#   build                 собрать с -g -O0
#   run                   собрать и запустить
#   asm <att|intel> <O>   C/C++ → ассемблер (gcc -S), открыть в Zed
#   disasm <att|intel>    собрать и objdump -d (с исходником)
#   elf                   собрать и показать заголовки/секции/символы
#   strace | ltrace | valgrind
#   sanitize              собрать с ASan+UBSan и запустить
#   gdb [pwndbg|gef]      собрать и открыть gdb в терминале (TUI или плагин)
#   man [слово]           man 2 → man 3 → man 7; без слова спросит
set -euo pipefail

action=${1:?действие}
file=${2:-}
shift 2 || shift $#

out_dir=${XDG_CACHE_HOME:-$HOME/.cache}/zed-ll
mkdir -p "$out_dir"

die() { echo "lowlevel: $*" >&2; exit 1; }

[[ $action == man ]] || [[ -f $file ]] || die "откройте C/C++/asm-файл"

name=$(basename -- "$file")
stem=${name%.*}
ext=${name##*.}
out=$out_dir/$stem

# Программа на голом _start (без libc) — собираем -nostdlib -static.
uses_start() { grep -qE '^\s*(\.globl|\.global|global)\s+_start\b' "$file"; }

build() {
  local san=${1:-}
  local flags=(-g -O0)
  if [[ -n $san ]]; then
    flags+=(-fsanitize=address,undefined -fno-omit-frame-pointer -fno-sanitize-recover=all)
    out=$out-san
  fi
  case $ext in
    c)
      gcc -std=gnu23 -Wall -Wextra "${flags[@]}" -o "$out" "$file" ;;
    cpp | cc | cxx)
      g++ -std=c++23 -Wall -Wextra "${flags[@]}" -o "$out" "$file" ;;
    s | S)
      # -no-pie: учебный код часто зовёт `call printf` без @PLT.
      if uses_start; then
        gcc -g -nostdlib -static -Wa,--noexecstack -o "$out" "$file"
      else
        gcc -g -no-pie -Wa,--noexecstack -o "$out" "$file"
      fi ;;
    asm | nasm)
      command -v nasm >/dev/null || die "нет nasm: sudo pacman -S nasm"
      nasm -f elf64 -g -F dwarf -o "$out.o" "$file"
      if uses_start; then
        ld -o "$out" "$out.o"
      else
        gcc -no-pie -z noexecstack -o "$out" "$out.o"
      fi ;;
    *) die "не знаю, как собрать .$ext" ;;
  esac
  ln -sfn "$(basename -- "$out")" "$out_dir/current"
}

need() { command -v "$1" >/dev/null || die "нет $1: sudo pacman -S ${2:-$1}"; }

case $action in
  build)
    build
    echo "→ $out"
    ;;
  run)
    build
    exec "$out" "$@"
    ;;
  sanitize)
    [[ $ext == c || $ext == cpp || $ext == cc || $ext == cxx ]] || die "санитайзеры — только для C/C++"
    build san
    exec "$out" "$@"
    ;;
  asm)
    syntax=${1:-intel}
    opt=${2:-2}
    case $ext in
      c) cc=(gcc -std=gnu23) ;;
      cpp | cc | cxx) cc=(g++ -std=c++23 -fno-exceptions) ;;
      *) die "gcc -S имеет смысл для C/C++" ;;
    esac
    asm=$out_dir/$stem.O$opt.$syntax.s
    # Без CFI/CET-шума; .loc/.file/.ident/.type/.size убираем — читать проще,
    # а файл всё ещё собирается.
    "${cc[@]}" -S -O"$opt" -masm="$syntax" -fno-asynchronous-unwind-tables \
      -fcf-protection=none -o - "$file" |
      sed -E '/^\s*\.(file|ident|loc|type|size)\b/d; /^\s*\.section\s+\.note/d' >"$asm"
    echo "→ $asm"
    [[ -n ${LL_NO_OPEN:-} ]] || zeditor "$asm"
    ;;
  disasm)
    syntax=${1:-intel}
    build
    # -S подмешивает исходник (есть -g); -C — demangle C++.
    # Для обычных бинарников прячем crt-обвязку: .init/.plt/.fini и функции
    # из crt1.o/crtbegin.o — остаётся только код самой программы.
    objdump -d -S -C --no-show-raw-insn -M "$syntax" "$out" |
      if uses_start; then cat; else
        awk '
          /^Disassembly of section /  { text = ($0 ~ /\.text:$/); next }
          /^[0-9a-f]+ <.*>:$/ {
            skip = ($0 ~ /<(_start|_dl_relocate_static_pie|deregister_tm_clones|register_tm_clones|__do_global_dtors_aux|frame_dummy)>:/)
          }
          text && !skip'
      fi
    ;;
  elf)
    build
    readelf -hW "$out"
    echo; readelf -lSW "$out"
    echo; echo "=== символы (nm -C, без служебных) ==="
    nm -C --defined-only "$out" | grep -v -E ' (_|\.)' || true
    if ! uses_start; then echo; echo "=== ldd ==="; ldd "$out" || true; fi
    ;;
  strace)
    need strace
    build
    exec strace -f "$out" "$@"
    ;;
  ltrace)
    need ltrace
    build
    exec ltrace -C "$out" "$@"
    ;;
  valgrind)
    need valgrind
    build
    exec valgrind --leak-check=full --show-leak-kinds=all --track-origins=yes "$out" "$@"
    ;;
  gdb)
    build
    gdb_args=(-q)
    case ${1:-} in
      pwndbg)
        [[ -f /usr/share/pwndbg/gdbinit.py ]] || die "нет pwndbg: sudo pacman -S pwndbg"
        gdb_args+=(-nx -x /usr/share/pwndbg/gdbinit.py) ;;
      gef)
        [[ -f /usr/share/gef/gef.py ]] || die "нет gef: sudo pacman -S gef"
        gdb_args+=(-nx -x /usr/share/gef/gef.py) ;;
      *)
        gdb_args+=(-tui -ex 'layout regs') ;;
    esac
    # _start-программы — с первой инструкции, остальные — с main.
    if uses_start; then gdb_args+=(-ex starti); else gdb_args+=(-ex start); fi
    exec gdb "${gdb_args[@]}" --args "$out" "$@"
    ;;
  man)
    word=${file:-}
    # __ask__ — подстановка tasks.json, когда в Zed ничего не выделено.
    [[ -n $word && $word != __ask__ ]] || read -rp "man: " word
    [[ -n $word ]] || exit 0
    for section in 2 3 7 1; do
      man -w "$section" "$word" >/dev/null 2>&1 && exec man "$section" "$word"
    done
    die "нет man-страницы для $word"
    ;;
  *)
    die "неизвестное действие: $action"
    ;;
esac
