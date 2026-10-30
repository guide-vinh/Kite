import AppKit

/// Sends the standard text-finder action "show find interface" along a window's responder chain: the focused
/// editor's text view (`usesFindBar`) shows its find bar. The sender's tag selects the action, as for the system's
/// own Find menu item, which SwiftUI's Edit menu does not provide.
@MainActor
enum TextFinderCommand {
    /// Shows the find bar of `window`'s first responder (the menu passes the key window); `false` when nothing in
    /// the responder chain handled the action.
    @discardableResult
    static func showFindInterface(in window: NSWindow?) -> Bool {
        guard let responder = window?.firstResponder else {
            return false
        }
        let sender = NSMenuItem()
        sender.tag = NSTextFinder.Action.showFindInterface.rawValue
        return responder.tryToPerform(#selector(NSResponder.performTextFinderAction(_:)), with: sender)
    }
}
