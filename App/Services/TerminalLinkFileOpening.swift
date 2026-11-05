import Foundation

/// What `TerminalEditorLinkRouter` asks of a project window's workspace to show a ⌘-clicked terminal file link
/// (brief T12w B3): open it at a position, or select it like a single click. `WorkspaceViewModel` conforms; tests
/// pass a fake.
@MainActor
protocol TerminalLinkFileOpening: AnyObject {
    /// Opens `url` like a single click and selects the 1-based `line` and `column`.
    @discardableResult
    func open(url: URL, line: Int, column: Int, length: Int) -> Task<Void, Never>
    /// Opens `url` like a single click on its tree row.
    @discardableResult
    func select(_ url: URL?) -> Task<Void, Never>
}

extension WorkspaceViewModel: TerminalLinkFileOpening {}
