import Cocoa

// Config file selects strategy at runtime (no recompile => grant stays valid):
//   off      -> pass everything through
//   negline  -> negate the line (int) delta axes, reversing scroll direction
// Only mouse events (phase 0/0) are affected; trackpad is always passed through.
// scrollflip.conf lives next to ScrollFlip.app, wherever this machine's copy
// of the repo happens to be — resolved from the running bundle rather than a
// hardcoded path so this doesn't break when cloned to a different machine/user.
let confPath = URL(fileURLWithPath: Bundle.main.bundlePath)
    .deletingLastPathComponent()
    .appendingPathComponent("scrollflip.conf")
    .path
let diagPath = "/tmp/scrollflip-diag.log"
func strategy() -> String {
    (try? String(contentsOfFile: confPath, encoding: .utf8))?
        .trimmingCharacters(in: .whitespacesAndNewlines).lowercased() ?? "off"
}
#if DEBUG
FileManager.default.createFile(atPath: diagPath, contents: nil)
let diag = try? FileHandle(forWritingTo: URL(fileURLWithPath: diagPath))
#else
let diag: FileHandle? = nil
#endif
func log(_ s: String) {
    diag?.write(Data(s.utf8))
}

let lineFields: [CGEventField] = [.scrollWheelEventDeltaAxis1, .scrollWheelEventDeltaAxis2]

func negateInt(_ event: CGEvent, _ fields: [CGEventField]) {
    for f in fields {
        event.setIntegerValueField(f, value: -event.getIntegerValueField(f))
    }
}

// Set by startEventTap() once created, so the callback can re-enable the tap
// after macOS disables it (e.g. for responding too slowly under load).
var tap: CFMachPort?

let callback: CGEventTapCallBack = { _, type, event, _ in
    if type == .tapDisabledByTimeout || type == .tapDisabledByUserInput {
        // Recover rather than going silently dead until the next login.
        if let tap = tap {
            CGEvent.tapEnable(tap: tap, enable: true)
        }
        return Unmanaged.passUnretained(event)
    }

    let phase = event.getIntegerValueField(.scrollWheelEventScrollPhase)
    let mom   = event.getIntegerValueField(.scrollWheelEventMomentumPhase)
    let isMouse = (phase == 0 && mom == 0)
    // Trackpad events are always passed through — check that before reading
    // scrollflip.conf from disk, since this callback runs on every scroll event.
    guard isMouse, strategy() == "negline" else {
        return Unmanaged.passUnretained(event)
    }

    negateInt(event, lineFields)
    // Read back so we can see whether the write actually stuck.
    log("negline after: line=\(event.getDoubleValueField(.scrollWheelEventDeltaAxis1))\n")
    return Unmanaged.passUnretained(event)
}

func startEventTap() {
    let mask = CGEventMask(1 << CGEventType.scrollWheel.rawValue)
    guard let newTap = CGEvent.tapCreate(
        tap: .cgSessionEventTap, place: .headInsertEventTap,
        options: .defaultTap, eventsOfInterest: mask,
        callback: callback, userInfo: nil
    ) else {
        FileHandle.standardError.write(Data("Failed to create event tap despite being trusted — try relaunching.\n".utf8))
        return
    }
    tap = newTap
    let src = CFMachPortCreateRunLoopSource(kCFAllocatorDefault, newTap, 0)
    CFRunLoopAddSource(CFRunLoopGetCurrent(), src, .commonModes)
    CGEvent.tapEnable(tap: newTap, enable: true)
    log("started strat=\(strategy())\n")
}

class AppActions: NSObject {
    // Exits non-zero: the .plist's KeepAlive.SuccessfulExit=false tells launchd
    // to respawn us on a non-zero exit but leave a clean (0) exit alone. That
    // lets launchd itself do the relaunching instead of us spawning a fresh
    // copy of ourselves — a process that relaunches *itself* is a classic
    // persistence-malware pattern and got this app Gatekeeper-flagged the one
    // time we tried it that way. Only actually restarts when installed via
    // install.sh; run standalone (e.g. via `open`), this just exits.
    @objc func restart() {
        exit(1)
    }
}
let appActions = AppActions()

let app = NSApplication.shared
app.setActivationPolicy(.accessory)

let statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
if let button = statusItem.button {
    let image = NSImage(systemSymbolName: "arrow.up.arrow.down.circle", accessibilityDescription: "ScrollFlip")
    image?.isTemplate = true
    button.image = image
}
let menu = NSMenu()
let restartItem = NSMenuItem(title: "Restart ScrollFlip", action: #selector(AppActions.restart), keyEquivalent: "r")
restartItem.target = appActions
menu.addItem(restartItem)
menu.addItem(NSMenuItem.separator())
let quitItem = NSMenuItem(title: "Quit ScrollFlip", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q")
quitItem.target = NSApp
menu.addItem(quitItem)
statusItem.menu = menu

// Trigger the Accessibility consent prompt once (this also registers us in
// System Settings → Privacy & Security → Accessibility), then poll without
// re-prompting until granted — on a timer rather than blocking the main
// thread, so the status item stays clickable (Quit works) while we wait.
let axOpts = [kAXTrustedCheckOptionPrompt.takeUnretainedValue() as String: true] as CFDictionary
if AXIsProcessTrustedWithOptions(axOpts) {
    startEventTap()
} else {
    FileHandle.standardError.write(Data("Waiting for Accessibility permission — grant it in System Settings…\n".utf8))
    // Retained by the run loop itself once scheduled; no need to hold a reference.
    _ = Timer.scheduledTimer(withTimeInterval: 1, repeats: true) { timer in
        if AXIsProcessTrusted() {
            timer.invalidate()
            startEventTap()
        }
    }
}

app.run()
