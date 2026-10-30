import AppKit

/// Sends a standard text-finder action along a window's responder chain: the focused editor's text view
/// (`usesFindBar`) shows its find bar, finds the next or previous match, or takes its selection as the find string.
/// The sender's tag selects the action, as for the system's own Find menu items, which SwiftUI's Edit menu does not
/// provide.
@MainActor
enum TextFinderCommand {
    /// Shows the find bar of `window`'s first responder (the menu passes the key window); `false` when nothing in
    /// the responder chain handled the action.
    @discardableResult
    static func showFindInterface(in window: NSWindow?) -> Bool {
        perform(.showFindInterface, in: window)
    }

    /// Sends `action` to `window`'s first responder; `false` when nothing in the responder chain handled it.
    @discardableResult
    static func perform(_ action: NSTextFinder.Action, in window: NSWindow?) -> Bool {
        guard let responder = window?.firstResponder else {
            return false
        }
        return responder.tryToPerform(#selector(NSResponder.performTextFinderAction(_:)), with: sender(for: action))
    }

    /// The menu item whose tag tells `performTextFinderAction(_:)` which action to run.
    static func sender(for action: NSTextFinder.Action) -> NSMenuItem {
        let sender = NSMenuItem()
        sender.tag = action.rawValue
        return sender
    }
}
