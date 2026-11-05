import AppKit
@testable import TerminalKit
import Testing

/// Drives the find bar of a `GridMouseHarness` view the way the menu and the user do (brief T12 B test 4): text-finder
/// actions by tag (as `TextFinderCommand` sends them), typing into the field through its delegate, and awaiting the
/// off-main search (no sleeps).
@MainActor
struct FindTestDriver {
    let harness: GridMouseHarness

    var view: TerminalGridView {
        harness.view
    }

    func controller() throws -> TerminalFindController {
        try #require(view.find)
    }

    func bar() throws -> TerminalFindBar {
        try controller().bar
    }

    /// A menu item whose tag names `action`, like the App's find menu items.
    static func sender(_ action: NSTextFinder.Action) -> NSMenuItem {
        let item = NSMenuItem()
        item.tag = action.rawValue
        return item
    }

    func perform(_ action: NSTextFinder.Action) {
        view.performTextFinderAction(Self.sender(action))
    }

    /// Types `query` into the field (replacing its text) and waits for the debounced search to finish.
    func search(_ query: String) async throws {
        let bar = try bar()
        bar.searchField.stringValue = query
        bar.controlTextDidChange(Notification(name: NSControl.textDidChangeNotification, object: bar.searchField))
        await settle()
    }

    /// Waits for the running search, if any.
    func settle() async {
        await view.find?.searchTask?.value
    }

    /// The index of the current match.
    func currentIndex() throws -> Int? {
        try controller().currentIndex
    }

    func matchCount() throws -> Int {
        try controller().result.matches.count
    }
}
