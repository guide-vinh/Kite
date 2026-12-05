import AppKit

/// An invisible view in a project window: turns window tabbing off for its window (so ⌘T stays New Terminal Tab and
/// no system tab items compete) and the system's window restoration off (Kite reopens the projects of the previous
/// run itself, `ProjectPickerViewModel.projectsToRestore()`; a window restored by the system comes back without its
/// project URL and would be a second window for the same project), closes the window when asked (`closesWindow`),
/// calls `onWillClose` when that window is about to close
/// (`NSWindow.willCloseNotification`; a real close, unlike SwiftUI's `onDisappear`, which may also run without one),
/// mirrors `isDocumentEdited` (the close button's dot), installs the `WindowCloseGuard` that asks before a window
/// with unsaved changes closes, brings the window forward for a quit question (`bringWindowForward()`) and puts it back
/// where it was after full screen (`FullScreenFrameKeeper`). It reports full screen entered and left
/// (`onFullScreenChange`) and puts a restored window back in full screen (`restoresFullScreen`, `FullScreenRestorer`).
/// It reports the window's frame after a move or resize (`onFrameChange`) and puts a restored window back at its
/// remembered frame (`restoresFrame`, `WindowFrameRecorder`).
final class ProjectWindowObserverView: NSView {
    /// Called once per close of the hosting window.
    var onWillClose: (() -> Void)?
    /// The window's document has unsaved changes.
    var isDocumentEdited = false {
        didSet {
            window?.isDocumentEdited = isDocumentEdited
        }
    }

    /// Asked before the window closes; `false` keeps it open (see `WindowCloseGuard`).
    var shouldClose: (@MainActor () -> Bool)? {
        get { closeGuard.shouldClose }
        set { closeGuard.shouldClose = newValue }
    }

    /// The window must close (its project is shown by another window, or it has none). Closed through `NSWindow`,
    /// which also works while the system is still restoring windows at launch.
    var closesWindow = false {
        didSet {
            closeWindowIfRequested()
        }
    }

    /// Called with the hosting window: at once when set while the view is in a window, and when it joins one.
    var onWindowAttached: (@MainActor (NSWindow) -> Void)? {
        didSet {
            if let window {
                onWindowAttached?(window)
            }
        }
    }

    /// Called when the hosting window becomes key, and when first set while it already is key.
    var onBecameKey: (@MainActor () -> Void)? {
        didSet {
            if oldValue == nil, window?.isKeyWindow == true {
                onBecameKey?()
            }
        }
    }

    /// Called with whether the hosting window is on screen: when first set while the view is in a window, and on each
    /// occlusion change (fully covered, minimised, app hidden). A partly covered window is on screen.
    var onOcclusionChange: (@MainActor (Bool) -> Void)? {
        didSet {
            if oldValue == nil {
                reportOcclusion()
            }
        }
    }

    /// Called with `true` when the hosting window entered full screen and `false` when it left it.
    var onFullScreenChange: (@MainActor (Bool) -> Void)?

    /// The hosting window was in full screen when the app last quit: it enters it again once on screen (once).
    var restoresFullScreen = false {
        didSet {
            restoreFullScreenIfAsked()
        }
    }

    /// Called with the window's frame after a move or resize outside full screen.
    var onFrameChange: (@MainActor (WindowFrame) -> Void)? {
        get { frameRecorder.onChange }
        set { frameRecorder.onChange = newValue }
    }

    /// The window's frame when the app last quit: the window opens there (once).
    var restoresFrame: WindowFrame? {
        didSet {
            restoreFrameIfAsked()
        }
    }

    let closeGuard = WindowCloseGuard()
    private let frameRecorder = WindowFrameRecorder()
    /// Puts the window back where it was after full screen (`FullScreenFrameKeeper`).
    private let fullScreenFrame = FullScreenFrameKeeper()
    private let fullScreenRestorer = FullScreenRestorer()
    private weak var observedWindow: NSWindow?

    override func viewWillMove(toWindow newWindow: NSWindow?) {
        super.viewWillMove(toWindow: newWindow)
        if let observedWindow, observedWindow !== newWindow {
            NotificationCenter.default.removeObserver(
                self, name: NSWindow.willCloseNotification, object: observedWindow
            )
            NotificationCenter.default.removeObserver(
                self, name: NSWindow.didBecomeKeyNotification, object: observedWindow
            )
            NotificationCenter.default.removeObserver(
                self, name: NSWindow.didChangeOcclusionStateNotification, object: observedWindow
            )
            for name in [NSWindow.didEnterFullScreenNotification, NSWindow.didExitFullScreenNotification] {
                NotificationCenter.default.removeObserver(self, name: name, object: observedWindow)
            }
            closeGuard.uninstall()
            fullScreenFrame.stop()
            frameRecorder.stop()
            fullScreenRestorer.cancel()
            self.observedWindow = nil
        }
    }

    override func viewDidMoveToWindow() {
        super.viewDidMoveToWindow()
        guard let window, window !== observedWindow else {
            return // Removed from its window, or already observing it.
        }
        window.tabbingMode = .disallowed
        window.isRestorable = false
        window.isDocumentEdited = isDocumentEdited
        closeGuard.install(on: window)
        fullScreenFrame.observe(window)
        frameRecorder.observe(window)
        observedWindow = window
        onWindowAttached?(window)
        NotificationCenter.default.addObserver(
            self,
            selector: #selector(windowWillClose(_:)),
            name: NSWindow.willCloseNotification,
            object: window
        )
        NotificationCenter.default.addObserver(
            self,
            selector: #selector(windowDidBecomeKey(_:)),
            name: NSWindow.didBecomeKeyNotification,
            object: window
        )
        NotificationCenter.default.addObserver(
            self,
            selector: #selector(windowDidChangeOcclusion(_:)),
            name: NSWindow.didChangeOcclusionStateNotification,
            object: window
        )
        for name in [NSWindow.didEnterFullScreenNotification, NSWindow.didExitFullScreenNotification] {
            NotificationCenter.default.addObserver(
                self, selector: #selector(windowFullScreenChanged(_:)), name: name, object: window
            )
        }
        reportOcclusion()
        closeWindowIfRequested()
        restoreFrameIfAsked()
        restoreFullScreenIfAsked()
    }

    /// Before full screen is restored, so leaving it returns to the remembered frame.
    private func restoreFrameIfAsked() {
        if let restoresFrame, window != nil {
            frameRecorder.restore(restoresFrame)
        }
    }

    @objc private func windowFullScreenChanged(_ notification: Notification) {
        onFullScreenChange?(notification.name == NSWindow.didEnterFullScreenNotification)
    }

    private func restoreFullScreenIfAsked() {
        if restoresFullScreen, let window {
            fullScreenRestorer.restore(window)
        }
    }

    @objc private func windowDidChangeOcclusion(_: Notification) {
        reportOcclusion()
    }

    private func reportOcclusion() {
        if let window {
            onOcclusionChange?(window.occlusionState.contains(.visible))
        }
    }

    /// Closes the window on the next main-actor turn, outside SwiftUI's view update.
    private func closeWindowIfRequested() {
        guard closesWindow, let window else {
            return
        }
        Task { @MainActor [weak window] in
            window?.close()
        }
    }

    /// A quit question is about to be shown as a sheet on this window: the app is activated (when quitting from the
    /// Dock it may not be) and the window is brought forward, so the sheet is visible.
    func bringWindowForward() {
        guard let window else {
            return
        }
        if !NSApp.isActive {
            AppActivator.activate()
        }
        Self.orderFront(window)
    }

    /// Whether this view's window is the window with `identity` (an `ObjectIdentifier` of an `NSWindow`).
    func isHosted(in identity: ObjectIdentifier) -> Bool {
        window.map(ObjectIdentifier.init) == identity
    }

    /// Deminiaturizes `window` if it is in the Dock, then makes it key and orders it in front.
    static func orderFront(_ window: NSWindow) {
        if window.isMiniaturized {
            window.deminiaturize(nil)
        }
        window.makeKeyAndOrderFront(nil)
    }

    /// Re-installs the close guard if the window's delegate was replaced after the view joined the window.
    func ensureCloseGuard() {
        if let window, !closeGuard.isInstalled {
            closeGuard.install(on: window)
        }
    }

    @objc private func windowWillClose(_: Notification) {
        onWillClose?()
    }

    @objc private func windowDidBecomeKey(_: Notification) {
        onBecameKey?()
    }
}
