import AppKit
import TerminalCore

/// ⌘-click on links (brief T12 B2, TE-SEC-03, ADR 0031 D9, Q5). A left press with ⌘ over a link takes the gesture
/// before mouse reporting and selection, so nothing is reported or selected; the link opens on the release when the
/// pointer is still on the pressed cell (no drag). ⌘-click elsewhere behaves as without the link layer. What opens
/// is decided by `TerminalLinkRouting` (a `path:line[:col]`: `TerminalPathLocationResolver`, off the main actor) and
/// done by the injected `linkHandler`; only the decision kind is logged. A folder path is a link only once the hover's
/// check found the folder (FOLDERLINK), so a ⌘-press on `/help` goes where it went before. A ⌘-press on a folder path
/// before that check finished (⌘ held for the press only) goes there too; the folder opens on the release
/// (`+FolderClick`).
extension TerminalGridView {
    /// Starts a link gesture for a ⌘-press over a link; false when the press is not on one (or ⌘ is not held).
    func beginLinkClick(with event: NSEvent, at point: CGPoint) -> Bool {
        mouse.commandFolderClick = nil
        guard event.modifierFlags.contains(.command), mouse.gesture == nil, !drawnRows.isEmpty else {
            return false
        }
        let position = textPosition(at: point, granularity: .word)
        let link = TerminalLinkHit.link(at: position, in: engine.reader())
        guard let target = foundPath(at: position, link: link, images: true, folders: true) ?? link else {
            mouse.commandFolderClick = TerminalLinkHit.folderPath(at: position, in: engine.reader()).map {
                ($0, position)
            }
            return false
        }
        mouse.gesture = .link(target, pressed: position)
        return true
    }

    /// The release of a link gesture: opens `target` when the release is on the pressed cell.
    func finishLinkClick(_ target: TerminalLinkTarget, pressed: TerminalTextPosition, at point: CGPoint) {
        guard textPosition(at: point, granularity: .word) == pressed else {
            logger.debug("Terminal link click dropped: the pointer moved off the link")
            return
        }
        openLinkTarget(target)
    }

    /// Opens what `target` stands for, at once.
    func openLinkTarget(_ target: TerminalLinkTarget) {
        if let image = target.imagePath {
            openImagePath(image, action: .view)
        } else if let folder = target.folderPath {
            openFolderPath(folder)
        } else if let location = target.pathLocation {
            openPathLocation(location)
        } else {
            openLink(target.uri)
        }
    }

    /// Decides what `uri` does (`TerminalLinkRouting`) and hands it to `linkHandler`.
    func openLink(_ uri: String) {
        let action = TerminalLinkRouting.action(for: uri, projectRoot: projectRoot, localHostNames: localHostNames)
        logger.info("Terminal link click: \(action.logLabel, privacy: .public)")
        TerminalLinkDispatch.perform(action, with: linkHandler)
    }

    /// A `path:line[:col]` (brief 49 P3): relative to the shell's folder (OSC 7, else the process's, through
    /// `shellFolder`), then the project root; resolved off the main actor, then handed to `linkHandler`. The task is
    /// kept in `pathLinkTask` (tests wait on it).
    func openPathLocation(_ location: TerminalPathLocation) {
        pathLinkTask = TerminalLinkDispatch.openPathLocation(
            location, projectRoot: projectRoot, shellFolder: pathLinkFolder, handler: linkHandler, logger: logger
        )
    }

    /// A printed image path (G11): resolved off the main actor like a `path:line[:col]`, then shown by `linkHandler`
    /// (the App's viewer, or Quick Look for `.quickLook`). The task is kept in `pathLinkTask`.
    func openImagePath(_ image: TerminalImagePath, action: TerminalImageRequest.Action) {
        pathLinkTask = TerminalLinkDispatch.openImagePath(
            image, action: action, projectRoot: projectRoot, shellFolder: pathLinkFolder, handler: linkHandler,
            logger: logger
        )
    }

    /// The folder a relative path is tried in first: the OSC 7 folder as of now, else the shell's (`shellFolder`).
    var pathLinkFolder: @MainActor () async -> URL? {
        let engineFolder = engine.workingDirectory.map { URL(filePath: $0, directoryHint: .isDirectory) }
        let shellFolder = shellFolder
        return {
            if let engineFolder {
                return engineFolder
            }
            return await shellFolder?()
        }
    }
}
