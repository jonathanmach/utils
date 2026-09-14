#!/bin/bash
# Installs ScrollFlip as a login agent by rendering the repo's plist template
# into ~/Library/LaunchAgents (the only place launchd auto-loads user agents
# from), with this machine's actual executable path filled in.
set -euo pipefail

DIR="$(cd "$(dirname "$0")" && pwd)"
TEMPLATE="$DIR/com.jonathanmach.scrollflip.plist"
LINK="$HOME/Library/LaunchAgents/com.jonathanmach.scrollflip.plist"
EXECUTABLE="$DIR/ScrollFlip.app/Contents/MacOS/ScrollFlip"

# Rebuild if the binary is missing, or any build input (source, entitlements,
# or the bundle's Info.plist — all three affect the code signature) has
# changed since the last build.
if [[ ! -x "$EXECUTABLE" \
    || "$DIR/scrollflip.swift" -nt "$EXECUTABLE" \
    || "$DIR/entitlements.plist" -nt "$EXECUTABLE" \
    || "$DIR/ScrollFlip.app/Contents/Info.plist" -nt "$EXECUTABLE" ]]; then
    "$DIR/build.sh"
fi

# Stop any running copy and unload a previous agent.
killall ScrollFlip 2>/dev/null || true
launchctl unload "$LINK" 2>/dev/null || true

# Render the template with this machine's path (never edit $LINK by hand —
# it's regenerated from $TEMPLATE every install). Remove any previous file or
# symlink first: writing through a stale symlink here would clobber whatever
# it pointed at instead of replacing it.
rm -f "$LINK"
sed "s|__SCROLLFLIP_EXECUTABLE__|$EXECUTABLE|" "$TEMPLATE" > "$LINK"

# Load + start it.
launchctl load "$LINK"

echo "Installed. ScrollFlip runs now and auto-starts at login."
echo "Config: $DIR/scrollflip.conf (mouse|trackpad|both|off | negline etc.)"
