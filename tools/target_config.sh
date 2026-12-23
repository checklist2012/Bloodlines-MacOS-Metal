# Source after setting HERE. Host translator remains in build/tools.
case "${TARGET:-macos}" in
  macos) BL_BUILD="$HERE/build"; BL_SDK=macosx; BL_MIN=26.0; BL_TRIPLE=arm64-apple-macos26; BL_LD_PLATFORM=macos ;;
  ios) BL_BUILD="$HERE/build/ios"; BL_SDK=iphoneos; BL_MIN=26.0; BL_TRIPLE=arm64-apple-ios26.0; BL_LD_PLATFORM=ios ;;
  *) echo "Unsupported TARGET: $TARGET" >&2; exit 2 ;;
esac
BL_SYSROOT="$(xcrun --sdk "$BL_SDK" --show-sdk-path)"
BL_SDK_VERSION="$(xcrun --sdk "$BL_SDK" --show-sdk-version)"
BL_CLANG="$(xcrun --sdk "$BL_SDK" --find clang)"
# Both Apple arm64 platforms use this ABI layout; derive from the actual compiler
# to keep generated IR in sync with SDK-dependent toolchain changes.
ARM64_DL="$(printf 'int x;\n' | "$BL_CLANG" -target "$BL_TRIPLE" -isysroot "$BL_SYSROOT" -x c -S -emit-llvm -o - - | sed -n 's/^target datalayout = "\(.*\)"$/\1/p')"
test -n "$ARM64_DL"
bl_cc() { "$BL_CLANG" -target "$BL_TRIPLE" -isysroot "$BL_SYSROOT" "$@"; }
export BL_TRIPLE ARM64_DL
