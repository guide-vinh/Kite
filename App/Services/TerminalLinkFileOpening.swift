import Foundation
import TerminalKit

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
    /// Shows a printed image path in the terminal's image viewer or Quick Look (G11); the task reads the tab's other
    /// images, `nil` when none runs.
    @discardableResult
    func showTerminalImage(_ request: TerminalImageRequest) -> Task<Void, Never>?
}

extension WorkspaceViewModel: TerminalLinkFileOpening {}
