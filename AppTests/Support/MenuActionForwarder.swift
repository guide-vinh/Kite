import AppKit

/// Stands in for a real menu item's target while a test sends it a key event, like `MenuActionRecorder`, but runs
/// `perform` (what the item's real action does for a key project window the hosted test app never has). `swap(into:)`
/// installs it, enables the item and returns a closure that puts the real target, action and enabled state back.
@MainActor
final class MenuActionForwarder: NSObject, NSMenuItemValidation {
    private let perform: @MainActor () -> Void

    init(_ perform: @escaping @MainActor () -> Void) {
        self.perform = perform
    }

    @objc func forward(_: Any?) {
        perform()
    }

    func validateMenuItem(_: NSMenuItem) -> Bool {
        true
    }

    func swap(into item: NSMenuItem) -> () -> Void {
        let (target, action, isEnabled) = (item.target, item.action, item.isEnabled)
        item.target = self
        item.action = #selector(forward(_:))
        item.isEnabled = true
        return {
            item.target = target
            item.action = action
            item.isEnabled = isEnabled
        }
    }
}
