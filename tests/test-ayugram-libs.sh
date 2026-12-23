#!/usr/bin/env bash
# Real ELF fixtures and a private package store. No network or root required.
set -euo pipefail
root=$(cd "$(dirname "$0")/../pkgs/ayugram-glass" && pwd)
tmp=$(mktemp -d)
trap 'rm -rf -- "$tmp"' EXIT
cd "$tmp"
mkdir bin patches packages usr usr/bin
cp "$root"/{update.sh,check-libs.sh} .
touch PKGBUILD
printf 'int fixture(void); int main(void) { return fixture(); }\n' > main.c
build_lib() {
    echo "int $2(void) { return 0; }" |
        cc -x c -shared -fPIC -Wl,-soname,"libfixture.so.$1" -o libfixture.so.1 -
}
expect_failure() {
    if "$@" >log 2>&1; then echo "Unexpected success: $*" >&2; exit 1; fi
}
build_lib 1 fixture
cc main.c -L. -l:libfixture.so.1 -Wl,-rpath,"$tmp" -o broken
./check-libs.sh "$tmp/broken"
mv libfixture.so.1 original.so
expect_failure ./check-libs.sh "$tmp/broken"
grep -q 'not found' log
build_lib 1 other
expect_failure ./check-libs.sh "$tmp/broken"
grep -q 'undefined symbol' log
build_lib 2 fixture
expect_failure ./check-libs.sh "$tmp/broken"
grep -q 'SONAME=libfixture.so.2' log

# Exercise a same-version repair without touching the system package.
export FIXTURE=$tmp PATH="$tmp/bin:$PATH"
export ARCHIVE=ayugram-desktop-glass-1-1-$(uname -m).pkg.tar.zst
sed -i "s|/usr/bin/AyuGram|$tmp/usr/bin/AyuGram|g" update.sh check-libs.sh
cp broken usr/bin/AyuGram
bsdtar -cf "packages/$ARCHIVE" usr/bin/AyuGram
cat > bin/pacman <<'SCRIPT'
#!/bin/bash
echo 'ayugram-desktop-glass 1-1'
SCRIPT
cat > bin/makepkg <<'SCRIPT'
#!/bin/bash
set -eu
case $1 in
    --printsrcinfo) ;;
    --packagelist) echo "$PWD/$ARCHIVE" ;;
    --syncdeps)
        mkdir -p usr/bin
        cp "$CANDIDATE" usr/bin/AyuGram
        bsdtar -cf "$ARCHIVE" usr/bin/AyuGram
        ;;
    *) exit 1 ;;
esac
SCRIPT
cat > bin/sudo <<'SCRIPT'
#!/bin/bash
set -eu
[[ $1 == pacman && $2 == -U ]]
echo install >> "$FIXTURE/installs"
bsdtar -C "$FIXTURE" -xf "$3" usr/bin/AyuGram
SCRIPT
chmod +x bin/*
export CANDIDATE=$tmp/broken
expect_failure ./update.sh --repair
grep -q 'Установка отменена' log
[[ ! -e installs ]]
export CANDIDATE=/usr/bin/true
./update.sh --repair
cmp usr/bin/AyuGram "$CANDIDATE"
bsdtar -xOf "packages/previous/$ARCHIVE" usr/bin/AyuGram | cmp - broken
./update.sh --repair
[[ $(wc -l < installs) == 1 ]]
echo "AyuGram library tests passed"
