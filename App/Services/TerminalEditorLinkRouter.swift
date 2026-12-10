import Foundation
import os
import TerminalKit

/// Opens a ⌘-clicked `file://` link from a Kite terminal in the editor of the window that shows the session's project
/// (brief T12w B3). With a line target: `open(url:line:column:)` (column 1 when the link names none); without:
/// `select(_:)`, like a single click on the file's tree row. No open window for that project root: logged (no path,
/// no URL) and nothing happens.
///
/// The terminal session provider is built before the workspace registry, so `AppEnvironment` sets `lookup` right
/// after creating the registry; it is held weakly (the environment owns the registry).
@MainActor
final class TerminalEditorLinkRouter {
    /// The 1-based column used when the link names only a line.
    static let defaultColumn = 1
    /// No characters selected: the caret is placed at the position.
    static let selectionLength = 0

    weak var lookup: (any TerminalLinkWorkspaceLookup)?
    private let logger: Logger

    init(logger: Logger, lookup: (any TerminalLinkWorkspaceLookup)? = nil) {
        self.logger = logger
        self.lookup = lookup
    }

    /// Shows `link` in its project's window; returns the workspace's task, or `nil` when no window shows the project.
    @discardableResult
    func open(_ link: TerminalEditorLink) -> Task<Void, Never>? {
        guard let workspace = lookup?.terminalLinkWorkspace(for: link.projectRoot) else {
            logger.info("Terminal file link not opened: no open window shows its project")
            return nil
        }
        guard let target = link.line else {
            return workspace.select(link.fileURL)
        }
        return workspace.open(
            url: link.fileURL, line: target.line, column: target.column ?? Self.defaultColumn,
            length: Self.selectionLength
        )
    }

    /// Shows a printed image path (G11) in the window of its session's project; nothing (logged without the path)
    /// when the session has no project or no window shows it.
    @discardableResult
    func openImage(_ request: TerminalImageRequest) -> Task<Void, Never>? {
        guard let root = request.projectRoot, let workspace = lookup?.terminalLinkWorkspace(for: root) else {
            logger.info("Terminal image path not shown: no open window shows its project")
            return nil
        }
        return workspace.showTerminalImage(request)
    }
}
