import AppKit

/// What a project window's view remembers about its `NSWindow` between updates without redrawing: whether it is on
/// screen (the bell's "in view", reported only on occlusion changes), and the window itself (a project switch takes
/// the keyboard from the project it hides, UX1-02).
@MainActor
final class ProjectWindowScreenState {
    var isOnScreen = true
    weak var window: NSWindow?
}
