import AppKit

/// Decides whether the Edit menu's find items (Find…, Find Next, Find Previous, Use Selection for Find) are enabled,
/// and performs them, for the key project window's editor or its focused Kite terminal (brief T12w A).
///
/// Enabled when:
/// - the window's active editor tab shows a document (the editor's rule, unchanged), **or**
/// - the workspace's terminal has keyboard focus (`TerminalTabsViewModel.isTerminalFocused`, its find field
///   included) **and** the window's responder chain has a target for `performTextFinderAction(_:)`. For Find… that
///   target must also validate the action (`NSUserInterfaceValidations`; a target without validation counts as
///   valid, as in AppKit). Find Next, Find Previous and Use Selection for Find need only the target: SwiftUI
///   re-evaluates the item only when observed state changes, so the terminal's own answer (a query typed, a
///   selection made) would go stale.
///
/// Performing: with the terminal focused, the action is validated again against the current first responder when the
/// item fires and is dropped when it does not validate (e.g. Find Next with an empty query). Otherwise it is sent as
/// before (`TextFinderCommand`).
@MainActor
enum FindMenuRouter {
    private static let selector = #selector(NSResponder.performTextFinderAction(_:))

    static func isEnabled(
        _ action: NSTextFinder.Action,
        hasEditorDocument: Bool,
        terminalFocused: Bool,
        window: NSWindow?
    ) -> Bool {
        if hasEditorDocument {
            return true
        }
        guard terminalFocused, let target = target(in: window) else {
            return false
        }
        guard action == .showFindInterface else {
            return true
        }
        return validates(action, target: target)
    }

    /// The item fired: the active diff tab takes it, also from the Changes list (the diff takes the keyboard), unless
    /// the terminal has focus.
    static func perform(_ action: NSTextFinder.Action, workspace: WorkspaceViewModel?, window: NSWindow?) {
        let terminalFocused = workspace?.terminal.isTerminalFocused ?? false
        if !terminalFocused, let handle = workspace?.editorTabs.activeTab?.diff?.handle {
            handle.perform(action)
        } else {
            perform(action, terminalFocused: terminalFocused, window: window)
        }
    }

    /// Sends `action` to `window`'s first responder; with `terminalFocused` only when it validates now. `false` when
    /// nothing was performed.
    @discardableResult
    static func perform(_ action: NSTextFinder.Action, terminalFocused: Bool, window: NSWindow?) -> Bool {
        if terminalFocused {
            guard let target = target(in: window), validates(action, target: target) else {
                return false
            }
        }
        return TextFinderCommand.perform(action, in: window)
    }

    /// The first responder of `window`'s chain (from its first responder up) that implements the text-finder action:
    /// the one `TextFinderCommand.perform` reaches.
    private static func target(in window: NSWindow?) -> NSResponder? {
        var responder = window?.firstResponder
        while let current = responder {
            if current.responds(to: selector) {
                return current
            }
            responder = current.nextResponder
        }
        return nil
    }

    private static func validates(_ action: NSTextFinder.Action, target: NSResponder) -> Bool {
        guard let validator = target as? any NSUserInterfaceValidations else {
            return true
        }
        let item = TextFinderCommand.sender(for: action)
        item.action = selector
        return validator.validateUserInterfaceItem(item)
    }
}
