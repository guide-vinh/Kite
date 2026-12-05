#if DEBUG
import AppKit
import os

/// SECONDSCREEN: keeps the live-check copy's windows on the screen the harness chose (`LiveCheckScreenPolicy`), so the
/// person keeps the main display while checks run. Debug builds only: this file is compiled out of Release
/// (`scripts/check-livecheck-hooks.sh` checks the Release app has none of it), and it starts only in the copy launched
/// with the screen argument, in every run mode.
///
/// Every titled top-level window (project windows, Welcome, Settings, a stand-alone open panel) is centred on the
/// target screen's visible frame, at its own size (clamped to it), as soon as it exists (before AppKit orders it in
/// when possible), unless it already lies on that screen; afterwards it is put back only if its centre leaves the
/// screen. The copy's windows open without AppKit's order-in animation, which would keep drawing on the main display
/// after a move. Sheets and child windows follow their parent; full-screen windows are left alone. Placing sets the frame only: it never orders a window front, makes it
/// key or activates the app, so a background run takes no focus. Nothing but window numbers and frames is logged.
@MainActor
final class LiveCheckWindowPlacer: NSObject {
    private let displayID: UInt32
    private let logger: Logger
    /// Windows already handled (by identity: a window never ordered in has no window number yet).
    private var seen: Set<ObjectIdentifier> = []
    private var isPlacing = false

    private init(displayID: UInt32, logger: Logger) {
        self.displayID = displayID
        self.logger = logger
        super.init()
    }

    /// The placer when this launch asks for it (copy bundle id and screen argument or variable), `nil` otherwise.
    static func installIfRequested(bundle: Bundle, arguments: [String], logger: Logger) -> LiveCheckWindowPlacer? {
        guard let bundleID = bundle.bundleIdentifier,
              let displayID = LiveCheckScreenPolicy.displayID(
                  bundleID: bundleID, arguments: arguments, environment: ProcessInfo.processInfo.environment
              )
        else { return nil }
        let placer = LiveCheckWindowPlacer(displayID: displayID, logger: logger)
        // AppKit's own switch for window open/close animations, set in this process's registration domain only (the
        // copy's; nothing is written): a window AppKit orders in before the placer sees it then shows on the main
        // display for one run-loop pass, not for a whole animation.
        UserDefaults.standard.register(defaults: [Self.windowAnimationsKey: false])
        placer.observeRunLoop()
        if !exchangeOrdering() {
            logger.error("Live-check window placer: NSWindow ordering not found; placing after ordering only")
        }
        // Just before a window is ordered in (`+Order`), and when one comes on screen, moves to another screen, or the
        // displays change.
        for name in [
            willOrder, NSWindow.didChangeOcclusionStateNotification, NSWindow.didChangeScreenNotification,
            NSApplication.didChangeScreenParametersNotification,
        ] {
            NotificationCenter.default.addObserver(
                placer, selector: #selector(windowsMayHaveChanged(_:)), name: name, object: nil
            )
        }
        logger.info("Live-check window placer: display \(displayID, privacy: .public)")
        return placer
    }

    /// Every main run-loop pass, in every mode, twice before the loop sleeps: just before Core Animation commits the
    /// pass's changes (`commitOrder`), and last of all (`lastOrder`), since AppKit and SwiftUI order windows in from
    /// their own observers after the first. A background copy gets no events, so without the last check a window
    /// ordered in late stayed on the main display until something woke the loop (5 s at a relaunch). A placement
    /// in the last check wakes the loop once more so the move is committed at once.
    private func observeRunLoop() {
        for (order, wakes) in [(Self.commitOrder, false), (Self.lastOrder, true)] {
            let observer = CFRunLoopObserverCreateWithHandler(
                kCFAllocatorDefault, CFRunLoopActivity.beforeWaiting.rawValue, true, order
            ) { [weak self] _, _ in
                // The main run loop calls its observers on the main thread.
                MainActor.assumeIsolated {
                    if self?.placeWindows() == true, wakes {
                        CFRunLoopWakeUp(CFRunLoopGetMain())
                    }
                }
            }
            CFRunLoopAddObserver(CFRunLoopGetMain(), observer, .commonModes)
        }
    }

    /// Core Animation's transaction commit runs at order 2 000 000 of `beforeWaiting`; this runs just before it.
    private static let commitOrder: CFIndex = 1_999_999
    /// AppKit's user default for automatic window animations.
    private static let windowAnimationsKey = "NSAutomaticWindowAnimationsEnabled"
    /// After every other `beforeWaiting` observer.
    private static let lastOrder = CFIndex.max

    @objc private func windowsMayHaveChanged(_ notification: Notification) {
        placeWindows(including: notification.object as? NSWindow)
    }

    /// Places what needs it among the app's windows and `extra` (a window about to be ordered in); `true` when a
    /// window was moved.
    @discardableResult
    private func placeWindows(including extra: NSWindow? = nil) -> Bool {
        guard !isPlacing, let screen = targetScreen() else { return false }
        isPlacing = true
        defer { isPlacing = false }
        var moved = false
        let windows = NSApp.windows + (extra.map { [$0] } ?? [])
        for window in windows where Self.isPlaceable(window) {
            let isNew = seen.insert(ObjectIdentifier(window)).inserted
            if isNew {
                // AppKit's order-in animation keeps drawing where it started even after a move: a window placed
                // during it still showed on the main display for its 0.2 s. The copy's windows open without it.
                window.animationBehavior = .none
            }
            // A window not on screen yet is placed only when new (before AppKit orders it in); a known hidden one
            // (a closed Settings window kept for reuse) waits until it is about to show.
            guard isNew || window.isVisible || window === extra,
                  LiveCheckScreenPolicy.needsPlacement(window.frame, isNew: isNew, screenFrame: screen.frame)
            else { continue }
            let frame = LiveCheckScreenPolicy.centred(window.frame, in: screen.visibleFrame)
            window.setFrame(frame, display: false)
            moved = true
            let number = window.windowNumber
            logger.info("Live-check window placer: window \(number, privacy: .public) → \(frame.debugDescription)")
        }
        return moved
    }

    /// The target screen while it is connected, `nil` otherwise (the windows then stay where AppKit put them).
    private func targetScreen() -> NSScreen? {
        NSScreen.screens.first { screen in
            (screen.deviceDescription[NSDeviceDescriptionKey("NSScreenNumber")] as? NSNumber)?.uint32Value == displayID
        }
    }

    private static func isPlaceable(_ window: NSWindow) -> Bool {
        window.parent == nil && !window.isSheet && window.styleMask.contains(.titled)
            && !window.styleMask.contains(.fullScreen)
    }
}
#endif
