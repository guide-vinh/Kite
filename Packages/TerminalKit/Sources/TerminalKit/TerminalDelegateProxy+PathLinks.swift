import Foundation
import TerminalCore

/// SwiftTerm engine: a ⌘-clicked `path:line[:col]` (`KiteTerminalView+PathLinks` finds it; brief 49 P3) goes the way
/// it goes on the Kite engine: resolved off the main actor against the shell's folder, then the project root, and
/// handed to `fileLinkHandler` (editor inside the project, Finder outside, nothing when missing).
extension TerminalDelegateProxy {
    func openPathLocation(_ location: TerminalPathLocation, shellFolder: @escaping @MainActor () async -> URL?) {
        guard let fileLinkHandler else {
            logger.debug("Ignored a terminal path link: no file handler")
            return
        }
        pathLinkTask = TerminalLinkDispatch.openPathLocation(
            location, projectRoot: projectRoot, shellFolder: shellFolder, handler: fileLinkHandler, logger: logger
        )
    }

    /// A printed image path (G11), resolved and shown as on the Kite engine (`TerminalLinkDispatch.openImagePath`).
    func openImagePath(
        _ image: TerminalImagePath,
        action: TerminalImageRequest.Action,
        shellFolder: @escaping @MainActor () async -> URL?
    ) {
        guard let fileLinkHandler else {
            logger.debug("Ignored a terminal image path: no file handler")
            return
        }
        pathLinkTask = TerminalLinkDispatch.openImagePath(
            image, action: action, projectRoot: projectRoot, shellFolder: shellFolder, handler: fileLinkHandler,
            logger: logger
        )
    }
}
