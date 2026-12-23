#!/bin/sh
set -eu
BIN="${1:?usage: verify_ios_binary.sh app-executable}"
test "$(xcrun lipo -archs "$BIN")" = arm64
build="$(xcrun vtool -show-build "$BIN")"
printf '%s\n' "$build"
printf '%s\n' "$build" | grep -Eq 'platform[[:space:]]+IOS([[:space:]]|$)'
libs="$(xcrun otool -L "$BIN")"
printf '%s\n' "$libs"
if printf '%s\n' "$libs" | grep -E 'AppKit|Carbon|/opt/homebrew|/usr/local/'; then
    echo 'Unexpected desktop dependency' >&2; exit 1
fi
if xcrun otool -l "$BIN" | awk '/^ *initprot / && $2 ~ /[xX]0*7$/ { found=1 } END { exit !found }'; then
    echo 'Writable/executable segment found' >&2; exit 1
fi
