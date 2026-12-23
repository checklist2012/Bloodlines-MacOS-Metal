#!/bin/sh
# Package a device app. Without SIGN_IDENTITY/PROFILE it is an unsigned IPA to
# sign using your own normal sideloading workflow; it is NOT directly installable.
set -eu
HERE="$(cd "$(dirname "$0")/.." && pwd)"
APP="${1:?usage: package_ios.sh /path/to/Bloodlines.app output.ipa}"
OUT="${2:?output IPA required}"
if [ -n "${SIGN_IDENTITY:-}" ]; then
    : "${PROFILE:?set path to a matching development provisioning profile}"
    : "${ENTITLEMENTS:?set path to entitlements authorized by this profile}"
    cp "$PROFILE" "$APP/embedded.mobileprovision"
    codesign --force --sign "$SIGN_IDENTITY" --entitlements "$ENTITLEMENTS" "$APP"
    codesign --verify --strict --verbose=2 "$APP"
else
    echo "Packaging unsigned (requires normal device signing before installation)." >&2
fi
TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT
mkdir "$TMP/Payload"
ditto "$APP" "$TMP/Payload/$(basename "$APP")"
mkdir -p "$(dirname "$OUT")"
OUT="$(cd "$(dirname "$OUT")" && pwd)/$(basename "$OUT")"
rm -f "$OUT"
(cd "$TMP" && zip -qry "$OUT" Payload)
echo "IPA: $OUT"
