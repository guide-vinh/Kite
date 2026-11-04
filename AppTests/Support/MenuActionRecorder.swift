import AppKit

/// Stands in for a real menu item's target while a test sends it a key event: records that the action was sent, so
/// the hosted app's real state (font sizes, windows) is not changed. `swap(into:)` installs it and returns a closure
/// that puts the real target, action and enabled state back. It also enables the item: in a menu that does not
/// auto-enable (SwiftUI's submenus, e.g. View > Tool Windows) SwiftUI sets `isEnabled` itself, `false` while no
/// project window is key, which the hosted test app never has; the recorder stands in for that window.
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
        let (target, action, isEnabled) = (item.target, item.action, item.isEnabled)
        item.target = self
        item.action = #selector(record(_:))
        item.isEnabled = true
        return {
            item.target = target
            item.action = action
            item.isEnabled = isEnabled
        }
    }
}
