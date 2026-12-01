# ScrollFlip

Flips the direction of physical mouse scroll wheel events system-wide (trackpad scrolling is always left untouched). Runs as a background login agent with a small menu-bar icon.

## Install

```sh
./install.sh
```

Builds the app, signs it, and installs it as a `launchd` login agent (`~/Library/LaunchAgents/com.jonathanmach.scrollflip.plist`), starting it immediately and on every login.

The first run will need one manual step: grant Accessibility permission in **System Settings → Privacy & Security → Accessibility** (the app should prompt and/or appear in the list — if it doesn't, add it with the **+** button, pointing at `ScrollFlip.app`).

The app is signed ad-hoc, so after every rebuild macOS treats it as a new app: remove ScrollFlip from the Accessibility list and add it again. To keep the grant across rebuilds, set `SCROLLFLIP_IDENTITY` to a valid (non-revoked) Apple Development identity — but if that certificate is ever revoked, macOS will kill the app and flag it as malware.

## Configure

Edit `scrollflip.conf` to one of:

| Value     | Effect                             |
|-----------|-------------------------------------|
| `off`     | pass everything through unchanged   |
| `negline` | flip mouse scroll direction         |

No rebuild needed — it's read on every scroll event.

## Menu bar

Click the icon for **Restart** (quits; `launchd`'s `KeepAlive` brings it back) and **Quit** (stops it for good, until next login or `./install.sh`).

## Uninstall

```sh
launchctl unload ~/Library/LaunchAgents/com.jonathanmach.scrollflip.plist
rm ~/Library/LaunchAgents/com.jonathanmach.scrollflip.plist
```
