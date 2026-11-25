import Foundation

/// G11: sends a session's printed image paths to the App (`TerminalImageRequest`, with the session's id and project
/// root). The providers call it right after making a session; without it an existing image is revealed in Finder.
extension WorkspaceTerminalLinkHandler {
    func routeImages(
        sessionID: UUID,
        projectRoot: URL?,
        to open: @escaping @MainActor (TerminalImageRequest) -> Void
    ) {
        onOpenImage = { fileURL, exists, action in
            open(TerminalImageRequest(
                fileURL: fileURL, fileExists: exists, projectRoot: projectRoot, sessionID: sessionID, action: action
            ))
        }
    }
}

extension KiteTerminalSession {
    /// Printed image paths of this session go to `open` (G11).
    func routeImages(to open: @escaping @MainActor (TerminalImageRequest) -> Void) {
        (gridView.linkHandler as? WorkspaceTerminalLinkHandler)?.routeImages(
            sessionID: id, projectRoot: configuration.projectRoot, to: open
        )
    }
}

extension SwiftTermSession {
    /// Printed image paths of this session go to `open` (G11).
    func routeImages(to open: @escaping @MainActor (TerminalImageRequest) -> Void) {
        (delegateProxy.fileLinkHandler as? WorkspaceTerminalLinkHandler)?.routeImages(
            sessionID: id, projectRoot: configuration.projectRoot, to: open
        )
    }
}
