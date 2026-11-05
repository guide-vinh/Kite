import AppKit

/// The two `NSWorkspace` calls the production link handler makes (brief T12 B2): a seam so tests never open a URL
/// or a Finder window.
@MainActor
protocol TerminalWorkspace: AnyObject {
    /// Opens a web URL in the default browser; false when it could not.
    func open(_ url: URL) -> Bool
    /// Shows the files in Finder, selected, without opening them.
    func activateFileViewerSelecting(_ fileURLs: [URL])
}

extension NSWorkspace: TerminalWorkspace {}
