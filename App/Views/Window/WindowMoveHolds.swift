import AppKit
import ObjectiveC

/// The holds that keep one window from moving (`WindowMoveBlockerView`): while at least one is taken the window is
/// not movable (`NSWindow.isMovable`); the last one dropped makes it movable again, if it was movable before the
/// first. Counted, so the pointer moving straight from one chip to the next (the next one's enter may come before the
/// last one's exit) never lets the window move in between. Kept on the window itself (an associated object), so each
/// window has its own and none outlives it.
@MainActor
final class WindowMoveHolds {
    private weak var window: NSWindow?
    private(set) var count = 0
    private var wasMovable = true

    private init(window: NSWindow) {
        self.window = window
    }

    /// `window`'s holds, made on first use.
    static func of(_ window: NSWindow) -> WindowMoveHolds {
        let key = unsafeBitCast(WindowMoveHolds.self, to: UnsafeRawPointer.self) // The class object: a stable key.
        if let holds = objc_getAssociatedObject(window, key) as? WindowMoveHolds {
            return holds
        }
        let holds = WindowMoveHolds(window: window)
        objc_setAssociatedObject(window, key, holds, .OBJC_ASSOCIATION_RETAIN_NONATOMIC)
        return holds
    }

    func take() {
        if count == 0, let window {
            wasMovable = window.isMovable
            window.isMovable = false
        }
        count += 1
    }

    func drop() {
        guard count > 0 else {
            return
        }
        count -= 1
        if count == 0, wasMovable {
            window?.isMovable = true
        }
    }
}
