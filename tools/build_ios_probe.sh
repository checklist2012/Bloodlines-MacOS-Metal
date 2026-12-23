#!/bin/sh
# Standalone VM and LLasm ABI smoke-test, no proprietary game files or runtime.
set -e
HERE="$(cd "$(dirname "$0")/.." && pwd)"
. "$HERE/tools/build_lock.sh"
TARGET=ios
. "$HERE/tools/target_config.sh"
LLVM="${LLVM:-/opt/homebrew/opt/llvm/bin}"
if [ ! -x "$HERE/build/tools/llasm" ]; then sh "$HERE/tools/build_tools.sh"; fi
test -x "$LLVM/opt" && test -x "$LLVM/llc"
SUPPORT="$HERE/third_party/SR/SR/llasm-support"
OUT="$BL_BUILD/probe"
APP="$OUT/BloodlinesProbe.app"
mkdir -p "$OUT"
rm -rf "$APP"
mkdir "$APP"
for name in invoke ios_abi_fixture; do
    case "$name" in invoke) src="$HERE/runtime/llasm/invoke.llasm";; *) src="$HERE/tests/$name.llasm";; esac
    "$HERE/build/tools/llasm" -m64 -ptrofs -O -I "$SUPPORT" -I "$HERE/runtime/llasm" "$src" -o "$OUT/$name.ll"
    "$LLVM/opt" -O2 -mtriple="$BL_TRIPLE" --data-layout="$ARM64_DL" "$OUT/$name.ll" -o "$OUT/$name.bc"
    "$LLVM/llc" -O2 -mtriple="$BL_TRIPLE" -filetype=obj "$OUT/$name.bc" -o "$OUT/$name.o"
done
bl_cc -std=c2x -O2 -DPTROFS_64BIT=1 -I"$HERE/runtime" -I"$SUPPORT" -c "$HERE/runtime/bl_vm.c" -o "$OUT/vm.o"
bl_cc -fobjc-arc -O2 -I"$HERE/runtime" -c "$HERE/ios/probe.m" -o "$OUT/probe.o"
bl_cc "$OUT/probe.o" "$OUT/vm.o" "$OUT/invoke.o" "$OUT/ios_abi_fixture.o" -framework UIKit -framework Metal -framework Foundation -o "$APP/Bloodlines"
cp "$HERE/ios/Info.plist" "$APP/Info.plist"
 /usr/libexec/PlistBuddy -c "Set :CFBundleIdentifier ${BUNDLE_ID:-org.local.bloodlines.probe}" "$APP/Info.plist"
 /usr/libexec/PlistBuddy -c 'Set :UIApplicationSceneManifest:UISceneConfigurations:UIWindowSceneSessionRoleApplication:0:UISceneDelegateClassName ProbeSceneDelegate' "$APP/Info.plist"
 /usr/libexec/PlistBuddy -c 'Set :CFBundleDisplayName Bloodlines Probe' "$APP/Info.plist"
sh "$HERE/tools/verify_ios_binary.sh" "$APP/Bloodlines"
sh "$HERE/tools/package_ios.sh" "$APP" "$OUT/BloodlinesProbe.ipa"
