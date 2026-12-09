import AppKit

/// An invisible view that applies a `WindowChrome` to the window it is in and reports the window's traffic-light
/// geometry.
///
/// The Welcome window and the project windows share one toolbar style (`.windowStyle` is fixed per scene and the
/// toolbar is set per content), so the title bar look is applied here. Both looks use full-size content with a
/// hidden, transparent title (no title band): Welcome hides the toolbar (`WindowChromeModifier`), the workspace keeps
/// an empty `.unifiedCompact` toolbar so the traffic lights sit at their standard position. `window.title` is left
/// alone (the SwiftUI navigation title sets it), so the Window menu, Mission Control and VoiceOver still get the
/// project name.
final class WindowChromeView: NSView {
    var chrome: WindowChrome = .workspace {
        didSet {
            if chrome != oldValue {
                apply()
            }
        }
    }

    /// Called with the window's traffic-light geometry whenever it is first known or changes.
    var onGeometryChange: ((TitlebarGeometry) -> Void)?
    private var reportedGeometry: TitlebarGeometry?
    /// Watch `titleVisibility` and `titlebarAppearsTransparent`, which SwiftUI sets back after this view's last update
    /// or layout pass (`observeTitlebar`).
    private var titlebarObservations: [NSKeyValueObservation] = []

    override func viewDidMoveToWindow() {
        super.viewDidMoveToWindow()
        observeTitlebar()
        apply()
    }

    override func layout() {
        super.layout()
        apply() // SwiftUI's toolbar bridging may reset the title bar after a change (e.g. hiding the toolbar).
    }

    /// Reports the window's geometry if it differs from the last report.
    func reportGeometry() {
        guard let window, let geometry = TitlebarGeometry(window: window), geometry != reportedGeometry else {
            return // Not in a window yet, no title bar, or unchanged.
        }
        reportedGeometry = geometry
        onGeometryChange?(geometry)
    }

    /// Applies `chrome` to the window. Idempotent: only properties that differ are set, so it is cheap to call on
    /// every update and layout pass.
    func apply() {
        guard let window else {
            return // Not in a window yet; `viewDidMoveToWindow` applies it.
        }
        if !window.styleMask.contains(.fullSizeContentView) {
            window.styleMask.insert(.fullSizeContentView)
        }
        if window.titleVisibility != .hidden {
            window.titleVisibility = .hidden
        }
        if !window.titlebarAppearsTransparent {
            window.titlebarAppearsTransparent = true
        }
        if chrome == .workspace {
            applyCompactToolbar(to: window)
        }
        showWindowButtons(of: window)
        reportGeometry()
    }

    /// Close, minimise and zoom stay visible in both looks (FIXBASICS: Welcome had none, BASICS2 bug 7).
    private func showWindowButtons(of window: NSWindow) {
        for kind in [NSWindow.ButtonType.closeButton, .miniaturizeButton, .zoomButton] {
            if let button = window.standardWindowButton(kind), button.isHidden {
                button.isHidden = false
            }
        }
    }

    /// Applies the chrome again whenever something undoes it:
    /// - SwiftUI sets `titleVisibility` back to `.visible` when the navigation title changes (e.g. a file opens). With
    ///   a visible title AppKit puts the toolbar's title view over the main column's top row, above the content, where
    ///   it takes the clicks meant for the editor tabs and the window-drag space; hiding the title removes that view
    ///   (hosted tests, brief 21 fix round 2). On macOS 15+ SwiftUI also removes the title item
    ///   (`WindowChromeModifier`); on macOS 14 this is the only guard.
    /// - SwiftUI turns `titlebarAppearsTransparent` off when it shows the Settings window again (it reuses the
    ///   window, so no new move to a window or layout pass follows): the title bar then draws its own background, a
    ///   lighter band over the shell in light mode (ST2, `SettingsWindowTitlebarTests`).
    private func observeTitlebar() {
        guard let window else {
            titlebarObservations = []
            return
        }
        titlebarObservations = [
            window.observe(\.titleVisibility) { [weak self] window, _ in
                // AppKit reports the change on the main thread (window properties are set there only).
                MainActor.assumeIsolated {
                    if window.titleVisibility != .hidden {
                        self?.apply()
                    }
                }
            },
            window.observe(\.titlebarAppearsTransparent) { [weak self] window, _ in
                MainActor.assumeIsolated { // As above.
                    if !window.titlebarAppearsTransparent {
                        self?.apply()
                    }
                }
            },
        ]
    }

    private func applyCompactToolbar(to window: NSWindow) {
        if window.toolbar == nil {
            window.toolbar = NSToolbar() // Empty: it only places the traffic lights (SwiftUI may vend its own).
        }
        if window.toolbarStyle != .unifiedCompact {
            window.toolbarStyle = .unifiedCompact
            window.layoutIfNeeded() // So the reported geometry is the compact row's.
        }
    }
}
