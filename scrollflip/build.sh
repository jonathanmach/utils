#!/bin/bash
# Compiles scrollflip.swift into the standalone `scrollflip` binary and into
# ScrollFlip.app (Info.plist is checked into git; only the executable and the
# code signature are regenerated here).
set -euo pipefail

DIR="$(cd "$(dirname "$0")" && pwd)"
cd "$DIR"

# Signed ad-hoc by default. Apple Development certs kept getting revoked
# (Apple's OCSP said so while the keychain still listed them as valid), and an
# app signed with a revoked cert gets SIGKILLed at launch and flagged by macOS
# as malware — repeatedly, under launchd's KeepAlive. Ad-hoc signing has no
# cert to revoke. The cost: each build has a new identity, so Accessibility
# must be re-granted after every rebuild (remove + re-add ScrollFlip.app in
# System Settings → Privacy & Security → Accessibility).
#
# Set SCROLLFLIP_IDENTITY to sign with a specific (non-revoked!) identity
# instead, if you want the grant to survive rebuilds.
IDENTITY="${SCROLLFLIP_IDENTITY:--}"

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
