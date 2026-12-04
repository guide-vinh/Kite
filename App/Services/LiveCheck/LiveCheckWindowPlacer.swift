#if DEBUG
import AppKit
import os

/// SECONDSCREEN: keeps the live-check copy's windows on the screen the harness chose (`LiveCheckScreenPolicy`), so the
/// person keeps the main display while checks run. Debug builds only: this file is compiled out of Release
/// (`scripts/check-livecheck-hooks.sh` checks the Release app has none of it), and it starts only in the copy launched
/// with the screen argument, in every run mode.
///
/// Every titled top-level window (project windows, Welcome, Settings, a stand-alone open panel) is centred on the
/// target screen's visible frame, at its own size (clamped to it), when it first shows, unless it already lies on that
/// screen; afterwards it is put back only if its centre leaves the screen. Sheets and child windows follow their
/// parent; full-screen windows are left alone. Placing sets the frame only: it never orders a window front, makes it
/// key or activates the app, so a background run takes no focus. Nothing but window numbers and frames is logged.
@MainActor
final class LiveCheckWindowPlacer: NSObject {
    private let displayID: UInt32
    private let logger: Logger
    private var seen: Set<Int> = []
    private var isPlacing = false

    private init(displayID: UInt32, logger: Logger) {
        self.displayID = displayID
        self.logger = logger
        super.init()
    }

    /// The placer when this launch asks for it (copy bundle id and screen argument), `nil` otherwise.
    static func installIfRequested(bundle: Bundle, arguments: [String], logger: Logger) -> LiveCheckWindowPlacer? {
        guard let bundleID = bundle.bundleIdentifier,
              let displayID = LiveCheckScreenPolicy.displayID(bundleID: bundleID, arguments: arguments)
        else { return nil }
        let placer = LiveCheckWindowPlacer(displayID: displayID, logger: logger)
        let center = NotificationCenter.default
        // After every event-loop pass (before the pass's drawing is committed), when a window comes on screen, moves
        // to another screen, or the displays change.
        for name in [
            NSApplication.didUpdateNotification, NSWindow.didChangeOcclusionStateNotification,
            NSWindow.didChangeScreenNotification, NSApplication.didChangeScreenParametersNotification,
        ] {
            center.addObserver(placer, selector: #selector(windowsMayHaveChanged(_:)), name: name, object: nil)
        }
        logger.info("Live-check window placer: display \(displayID, privacy: .public)")
        return placer
    }

    @objc private func windowsMayHaveChanged(_: Notification) {
        guard !isPlacing, let screen = targetScreen() else { return }
        isPlacing = true
        defer { isPlacing = false }
        for window in NSApp.windows where Self.isPlaceable(window) {
            let isNew = seen.insert(window.windowNumber).inserted
            guard LiveCheckScreenPolicy.needsPlacement(window.frame, isNew: isNew, screenFrame: screen.frame) else {
                continue
            }
            let frame = LiveCheckScreenPolicy.centred(window.frame, in: screen.visibleFrame)
            window.setFrame(frame, display: false)
            let number = window.windowNumber
            logger.info("Live-check window placer: window \(number, privacy: .public) → \(frame.debugDescription)")
        }
    }

    /// The target screen while it is connected, `nil` otherwise (the windows then stay where AppKit put them).
    private func targetScreen() -> NSScreen? {
        NSScreen.screens.first { screen in
            (screen.deviceDescription[NSDeviceDescriptionKey("NSScreenNumber")] as? NSNumber)?.uint32Value == displayID
        }
    }

    private static func isPlaceable(_ window: NSWindow) -> Bool {
        window.isVisible && window.parent == nil && !window.isSheet && window.styleMask.contains(.titled)
            && !window.styleMask.contains(.fullScreen)
    }
}
#endif
