import AppKit

/// A never-shown window whose key state the test sets (a test host cannot make a real window key). `setKey(_:)` posts
/// the same notification AppKit posts, so views observing it (SwiftTerm's caret, the Kite view) update as in the app.
@MainActor
final class SettableKeyWindow: NSWindow {
    private var reportsKey = true

    init(frame: NSRect) {
        super.init(contentRect: frame, styleMask: [.titled], backing: .buffered, defer: false)
        isReleasedWhenClosed = false
    }

    override var isKeyWindow: Bool {
        reportsKey
    }

    /// Becomes or resigns key, then announces it.
    func setKey(_ isKey: Bool) {
        reportsKey = isKey
        let name = isKey ? NSWindow.didBecomeKeyNotification : NSWindow.didResignKeyNotification
        NotificationCenter.default.post(name: name, object: self)
    }
}
