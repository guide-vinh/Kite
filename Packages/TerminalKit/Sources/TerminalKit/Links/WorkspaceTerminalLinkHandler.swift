import AppKit
import os

/// The production `TerminalLinkHandling` (brief T12 B2): web links open in the browser (`NSWorkspace.open`), files
/// are revealed in Finder (`activateFileViewerSelecting`) and files inside the project go to
/// `onOpenFileInEditor`, which the App sets; while it is nil they are revealed instead. **No file is ever launched.**
/// Only failures are logged, without the URL or the path.
@MainActor
final class WorkspaceTerminalLinkHandler: TerminalLinkHandling {
    /// Opens a project file in Kite's editor, at the link's line if it names one (App hook, set per session by
    /// `KiteTerminalSession`). Nil: the file is revealed in Finder.
    var onOpenFileInEditor: (@MainActor (URL, TerminalFileLine?) -> Void)?
    /// Shows a printed image path in the App's viewer or Quick Look (G11; set per session by the session, with its id).
    /// Nil: an existing image is revealed in Finder, a missing one does nothing.
    var onOpenImage: (@MainActor (URL, Bool, TerminalImageRequest.Action) -> Void)?
    private let workspace: any TerminalWorkspace
    private let logger: Logger
    private static let webSchemes: Set<String> = ["http", "https"]

    init(
        workspace: any TerminalWorkspace = NSWorkspace.shared,
        logger: Logger,
        onOpenFileInEditor: (@MainActor (URL, TerminalFileLine?) -> Void)? = nil
    ) {
        self.workspace = workspace
        self.logger = logger
        self.onOpenFileInEditor = onOpenFileInEditor
    }

    /// The handler of one session (both engines): project files go to `openFileInEditor` with the session's project
    /// root. With no opener or no project root its editor hook stays nil, so files are revealed in Finder.
    static func forSession(
        projectRoot: URL?,
        workspace: any TerminalWorkspace,
        logger: Logger,
        openFileInEditor: (@MainActor (TerminalEditorLink) -> Void)?
    ) -> WorkspaceTerminalLinkHandler {
        guard let projectRoot, let openFileInEditor else {
            return WorkspaceTerminalLinkHandler(workspace: workspace, logger: logger)
        }
        return WorkspaceTerminalLinkHandler(workspace: workspace, logger: logger) { fileURL, line in
            openFileInEditor(TerminalEditorLink(fileURL: fileURL, line: line, projectRoot: projectRoot))
        }
    }

    /// Opens only `http` / `https` URLs. The policy allows nothing else; this is checked again so that a file URL can
    /// never reach `open`, which would launch it.
    func openWeb(_ url: URL) {
        guard let scheme = url.scheme?.lowercased(), Self.webSchemes.contains(scheme) else {
            logger.error("Terminal link refused: not a web URL")
            return
        }
        if !workspace.open(url) {
            logger.error("Terminal link could not be opened in the browser")
        }
    }

    func openInEditor(_ fileURL: URL, line: TerminalFileLine?) {
        guard let onOpenFileInEditor else {
            revealInFinder(fileURL)
            return
        }
        onOpenFileInEditor(fileURL, line)
    }

    func revealInFinder(_ fileURL: URL) {
        workspace.activateFileViewerSelecting([fileURL])
    }

    /// Asks for a Finder window at the folder. `NSWorkspace.open` is not used: it hands the folder to whatever app
    /// opens folders, and would launch a package put in its place.
    func openFolder(_ folderURL: URL) {
        let path = folderURL.path(percentEncoded: false)
        if !workspace.selectFile(nil, inFileViewerRootedAtPath: path) {
            logger.error("Terminal folder could not be shown; selecting it in Finder instead")
            revealInFinder(folderURL)
        }
    }

    func openImage(_ fileURL: URL, fileExists: Bool, action: TerminalImageRequest.Action) {
        guard let onOpenImage else {
            if fileExists {
                revealInFinder(fileURL)
            }
            return
        }
        onOpenImage(fileURL, fileExists, action)
    }
}
