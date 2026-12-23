#!/bin/sh
# Recompile your own supported GOG files on an Apple silicon Mac, target device
# iOS, statically link all translated objects, and package a private local IPA.
set -e
HERE="$(cd "$(dirname "$0")/.." && pwd)"
GAME="${1:?usage: build_ios.sh /path/to/supported/GOG/Bloodlines}"
GAME="$(cd "$GAME" && pwd)"
. "$HERE/tools/build_lock.sh"
TARGET=ios; export TARGET
. "$HERE/tools/target_config.sh"
unset SR_INLINE
if [ ! -x "$HERE/build/tools/llasm" ] || [ ! -x "$HERE/build/tools/SRW" ]; then sh "$HERE/tools/build_tools.sh"; fi
# Explicitly reuse the existing device objects for runtime-only fixes.
if [ "${REUSE_MODULES:-0}" != 1 ]; then
    sh "$HERE/tools/rebuild_all.sh" "$GAME"
fi
OUT="$BL_BUILD/app"
APP="$OUT/Bloodlines.app"
mkdir -p "$OUT"
ALIASES="$OUT/aliases.txt"
: > "$ALIASES"
set --
for module in $(grep -v '^#' "$HERE/modules/modules.txt"); do
    base="$BL_BUILD/$module/$module"
    test -f "$base.o" && test -f "${base}_exports.o" || { echo "Missing iOS object: $module" >&2; exit 1; }
    set -- "$@" "$base.o" "${base}_exports.o"
    if [ -f "${base}_aliases.txt" ]; then cat "${base}_aliases.txt" >> "$ALIASES"; fi
done
sh "$HERE/tools/build_runtime.sh"
rm -rf "$APP"; mkdir "$APP"
bl_cc -std=c2x -g -O2 -DBL_IOS_APP -I"$HERE/runtime" -I"$BL_BUILD/runtime" -c "$HERE/tests/boot.c" -o "$OUT/boot.o"
bl_cc -g -O2 -fobjc-arc -I"$HERE/runtime" -c "$HERE/ios/main.m" -o "$OUT/main.o"
bl_cc "$OUT/main.o" "$OUT/boot.o" "$@" \
    -Wl,-export_dynamic -Xlinker -force_load -Xlinker "$BL_BUILD/runtime/libbl_runtime.a" \
    -Xlinker -alias_list -Xlinker "$ALIASES" \
    -Wl,-U,_fsr4mtl_create -Wl,-U,_fsr4mtl_encode -Wl,-U,_fsr4mtl_error -Wl,-U,_fsr4mtl_describe \
    -framework UIKit -framework Foundation -framework Metal -framework MetalFX -framework QuartzCore \
    -framework CoreGraphics -framework CoreText -framework AudioToolbox -framework GameController \
    -framework ImageIO -framework AVFoundation -framework CoreMedia -framework CoreVideo -lcompression -lz \
    -o "$APP/Bloodlines"
cp "$HERE/ios/Info.plist" "$APP/Info.plist"
mkdir -p "$APP/assets/fonts"
cp "$HERE"/assets/fonts/*.ttf "$HERE"/assets/fonts/*-OFL.txt "$APP/assets/fonts/"
 /usr/libexec/PlistBuddy -c "Set :CFBundleIdentifier ${BUNDLE_ID:-org.local.bloodlines.runtime}" "$APP/Info.plist"
sh "$HERE/tools/verify_ios_binary.sh" "$APP/Bloodlines"
sh "$HERE/tools/package_ios.sh" "$APP" "$OUT/Bloodlines.ipa"
