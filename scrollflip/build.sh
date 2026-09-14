#!/bin/bash
# Compiles scrollflip.swift into the standalone `scrollflip` binary and into
# ScrollFlip.app (Info.plist is checked into git; only the executable and the
# code signature are regenerated here).
set -euo pipefail

DIR="$(cd "$(dirname "$0")" && pwd)"
cd "$DIR"

# Signed with a real (free Apple Development) identity rather than ad-hoc so the
# code signature — and the Accessibility grant tied to it — stays stable across
# rebuilds. Ad-hoc (-s -) gives every build a unique identity, forcing a
# re-grant each time.
#
# Auto-detects the first valid (non-revoked) "Apple Development" cert in this
# machine's keychain, so a different machine (or a rotated cert on this one)
# needs no edits here. Override with SCROLLFLIP_IDENTITY if you need a specific
# one. Apple Development certs are periodically revoked/rotated; if none are
# found, generate a fresh one the way Xcode does — `xcodebuild
# -allowProvisioningUpdates` on any project using your team — then re-run.
if [[ -n "${SCROLLFLIP_IDENTITY:-}" ]]; then
    IDENTITY="$SCROLLFLIP_IDENTITY"
else
    IDENTITY="$(security find-identity -v -p codesigning 2>/dev/null \
        | grep "Apple Development" | grep -v REVOKED | head -1 \
        | awk '{print $2}' || true)"
fi
if [[ -z "$IDENTITY" ]]; then
    echo "No valid signing identity found. Set SCROLLFLIP_IDENTITY, or generate" >&2
    echo "one: xcodebuild -allowProvisioningUpdates on any project using your team." >&2
    exit 1
fi

# Pass "debug" to enable the /tmp/scrollflip-diag.log trace (off by default —
# the installed/production build should stay quiet).
SWIFT_FLAGS=""
if [[ "${1:-}" == "debug" ]]; then
    SWIFT_FLAGS="-DDEBUG"
fi

swiftc $SWIFT_FLAGS scrollflip.swift -o scrollflip

mkdir -p ScrollFlip.app/Contents/MacOS
cp scrollflip ScrollFlip.app/Contents/MacOS/ScrollFlip
codesign --force -o runtime -s "$IDENTITY" --entitlements entitlements.plist ScrollFlip.app

echo "Built scrollflip and ScrollFlip.app"
