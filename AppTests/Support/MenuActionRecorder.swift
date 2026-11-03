import AppKit

/// Stands in for a real menu item's target while a test sends it a key event: records that the action was sent, so
/// the hosted app's real state (font sizes, windows) is not changed. `swap(into:)` installs it and returns a closure
/// that puts the real target and action back.
@MainActor
final class MenuActionRecorder: NSObject, NSMenuItemValidation {
    private(set) var calls = 0

    @objc func record(_: Any?) {
        calls += 1
    }

    func validateMenuItem(_: NSMenuItem) -> Bool {
        true
    }

    func swap(into item: NSMenuItem) -> () -> Void {
        let (target, action) = (item.target, item.action)
        item.target = self
        item.action = #selector(record(_:))
        return {
            item.target = target
            item.action = action
        }
    }
}
