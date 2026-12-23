#!/usr/bin/env bash
# Открыть ссылку в w3m во вкладке терминала Zed (space o o / space o c).
#
# Использование: w3m-open.sh <файл> <строка> <колонка> <выделение> [cpp|zen]
#   cpp — офлайн-cppreference в w3m; zen — открыть в Zen вкладкой колонки Zed
#   (scripts/zen-open.py), а не в w3m.
#   - выделен URL         → открыть его;
#   - выделен текст       → поиск (DuckDuckGo lite; с cpp — офлайн-cppreference);
#   - ничего не выделено  → URL в строке под курсором (ближайший к колонке);
#   - URL в строке нет    → спросить URL или запрос.
# Строка берётся с диска — несохранённые правки не видны (сохраняйте: space w).
#
# cppreference.com закрыт проверкой Cloudflare, которую w3m не проходит, поэтому
# режим cpp и ссылки на cppreference.com открывают офлайн-копию
# (~/.local/share/cppreference, поиск — scripts/cppref.py).
#
# Основное в w3m: Tab/Shift-Tab — по ссылкам, Enter — перейти, B — назад,
# U — ввести URL, s — история, H — справка, q — выйти.
set -euo pipefail

file=${1:-}
row=${2:-0}
col=${3:-0}
selected=${4:-__none__}
mode=${5:-}

url_re='(https?|ftp|file)://[^][[:space:]<>"'\''`(){}]+'

cppref=$(dirname -- "$(realpath -- "$0")")/cppref.py

# Вкладка задачи закрывается сама (hide: always) — без паузы ошибку не увидеть.
fail() {
  echo "$*" >&2
  read -rp "Enter — закрыть" _
  exit 1
}

# В режиме cpp «поиск» — это локальный cppreference, а не веб.
search_url() {
  if [[ $mode == cpp ]]; then
    "$cppref" "$1" || fail ""
    return
  fi
  local q
  q=$(python3 -c 'import sys, urllib.parse; print(urllib.parse.quote_plus(sys.argv[1]))' "$1")
  # Zen — Google; w3m — DuckDuckGo lite: Google без JavaScript отдаёт
  # w3m заглушку вместо выдачи, а lite-версия DDG сделана под текстовые браузеры.
  if [[ $mode == zen ]]; then
    echo "https://www.google.com/search?q=$q"
  else
    echo "https://lite.duckduckgo.com/lite/?q=$q"
  fi
}

# URL из строки: тот, что накрывает колонку курсора, иначе первый.
url_on_line() {
  [[ -f $file && $row -gt 0 ]] || return 0
  sed -n "${row}p" "$file" | python3 -c '
import re, sys
line, col = sys.stdin.read(), int(sys.argv[1]) - 1
urls = list(re.finditer(r"(?:https?|ftp|file)://[^\s<>\x22\x27`(){}\[\]]+", line))
hit = next((m for m in urls if m.start() <= col <= m.end()), urls[0] if urls else None)
if hit:
    print(hit.group(0).rstrip(".,;:!?"))
' "$col"
}

target=
if [[ $selected != __none__ && -n ${selected//[[:space:]]/} ]]; then
  selected=$(printf '%s' "$selected" | tr '\n' ' ' | sed -E 's/^\s+|\s+$//g')
  if [[ $selected =~ ^$url_re$ ]]; then
    target=$selected
  else
    target=$(search_url "$selected")
  fi
elif [[ $mode != cpp ]]; then
  target=$(url_on_line)
fi

if [[ -z $target ]]; then
  prompt="URL или запрос: "
  [[ $mode == cpp ]] && prompt="cppreference: "
  read -rp "$prompt" input
  [[ -n $input ]] || exit 0
  if [[ $input =~ ^$url_re$ ]]; then
    target=$input
  elif [[ $mode != cpp && $input =~ ^[[:alnum:].-]+\.[[:alpha:]]{2,}(/.*)?$ ]]; then
    target=https://$input  # example.com/path без схемы
  else
    target=$(search_url "$input")
  fi
fi

# Ссылку на cppreference.com подменяем офлайн-страницей, если она есть
# (Zen проверку Cloudflare проходит — ему подмена не нужна).
if [[ $mode != zen && $target == http*cppreference.com/* ]]; then
  local_page=$("$cppref" --url "$target" 2>/dev/null) && target=$local_page
fi
# Поиск в cppreference внутри $(...) не нашёл ничего — fail уже показал ошибку.
[[ -n $target ]] || exit 1

[[ -n ${W3M_DRY_RUN:-} ]] && { echo "$target"; exit 0; }
if [[ $mode == zen ]]; then
  "$(dirname -- "$(realpath -- "$0")")/zen-open.py" "$target" || fail "не удалось открыть в Zen"
  exit 0
fi
command -v w3m >/dev/null || fail "нет w3m: sudo pacman -S w3m"
# meta_refresh: ссылки в выдаче DuckDuckGo ведут через страницу-редирект
# «Refresh (0 sec)» — без этой опции на ней приходится жать Enter ещё раз.
# accept_encoding=identity: иначе GitHub отдаёт сжатый ответ, который w3m не
# распаковывает («gzip: stdin: not in gzip format»).
exec w3m -o meta_refresh=1 -o accept_encoding=identity "$target"
