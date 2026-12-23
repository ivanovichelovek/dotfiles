#!/usr/bin/env bash
# Only inspect trusted local binaries. ldd -r resolves lazy relocations too.
set -euo pipefail
export LC_ALL=C
binary=${1:-/usr/bin/AyuGram}
for tool in ldd readelf; do
    command -v "$tool" >/dev/null || { echo "Не найден $tool" >&2; exit 2; }
done
if ! report=$(ldd -r "$binary" 2>&1); then
    echo "$report" >&2
    exit 1
fi
# ldd can exit successfully even with missing libraries or symbols.
if grep -E 'not found|undefined symbol|relocation error|symbol lookup error|cannot open shared object' <<<"$report" >&2; then
    exit 1
fi
bad=0
while read -r needed arrow path rest; do
    [[ $arrow == '=>' && $path == /* && $needed != /* ]] || continue
    if ! metadata=$(readelf -W -d "$path"); then exit 2; fi
    if [[ $metadata =~ \(SONAME\)[^[]*\[([^]]+)\] ]]; then
        actual=${BASH_REMATCH[1]}
        if [[ $actual != "$needed" ]]; then
            echo "$path: требуется $needed, внутри файла SONAME=$actual" >&2
            bad=1
        fi
    fi
done <<<"$report"
exit "$bad"
