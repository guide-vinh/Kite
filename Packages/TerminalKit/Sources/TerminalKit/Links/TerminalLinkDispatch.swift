import Foundation
import os
import TerminalCore

/// Hands a decided `TerminalLinkAction` to a `TerminalLinkHandling`, and runs the ⌘-click of a `path:line[:col]`
/// (brief 49 P3): the shell's folder is asked for, the path is resolved off the main actor
/// (`TerminalPathLocationResolver`), then the action is handed over here, on the main actor. Shared by both engines.
/// Only the action's kind is logged, never the path.
@MainActor
enum TerminalLinkDispatch {
    static func perform(_ action: TerminalLinkAction, with handler: any TerminalLinkHandling) {
        switch action {
        case let .openWeb(url):
            handler.openWeb(url)
        case let .openInEditor(fileURL, line):
            handler.openInEditor(fileURL, line: line)
        case let .revealInFinder(fileURL):
            handler.revealInFinder(fileURL)
        case let .openFolder(folderURL):
            handler.openFolder(folderURL)
        case .ignore:
            break
        }
    }

    /// Resolves and opens `location`; the returned task ends once the handler was called (or nothing was found).
    /// `shellFolder` is the session's current folder (`nil` when unknown: only the project root is tried).
    @discardableResult
    static func openPathLocation(
        _ location: TerminalPathLocation,
        projectRoot: String?,
        shellFolder: @escaping @MainActor () async -> URL?,
        handler: any TerminalLinkHandling,
        logger: Logger
    ) -> Task<Void, Never> {
        Task { @MainActor in
            let folder = await shellFolder()
            let action = await TerminalPathLocationResolver.action(
                for: location, shellFolder: folder, projectRoot: projectRoot
            )
            guard let action else {
                logger.debug("Terminal path link click: no such file")
                return
            }
            logger.info("Terminal path link click: \(action.logLabel, privacy: .public)")
            perform(action, with: handler)
        }
    }

    /// Looks `folder` up again off the main actor (`TerminalFolderPathResolver`, no automounts) and hands it to
    /// `handler`: a folder is opened in Finder, a package only selected. Nothing happens when it is gone.
    @discardableResult
    static func openFolderPath(
        _ folder: TerminalImagePath,
        handler: any TerminalLinkHandling,
        logger: Logger
    ) -> Task<Void, Never> {
        Task { @MainActor in
            let home = FileManager.default.homeDirectoryForCurrentUser
            guard let action = await TerminalFolderPathResolver.action(for: folder, home: home) else {
                logger.debug("Terminal folder path click: no such folder")
                return
            }
            logger.info("Terminal folder path click: \(action.logLabel, privacy: .public)")
            perform(action, with: handler)
        }
    }

    /// Resolves `image` off the main actor (`TerminalImagePathResolver`) and hands it to `handler` for `action`; the
    /// returned task ends once the handler was called (or nothing was found). Only the outcome is logged.
    @discardableResult
    static func openImagePath(
        _ image: TerminalImagePath,
        action: TerminalImageRequest.Action,
        projectRoot: String?,
        shellFolder: @escaping @MainActor () async -> URL?,
        handler: any TerminalLinkHandling,
        logger: Logger
    ) -> Task<Void, Never> {
        Task { @MainActor in
            let folders = await TerminalImagePathResolver.Folders(
                shellFolder: shellFolder(), projectRoot: projectRoot,
                home: FileManager.default.homeDirectoryForCurrentUser
            )
            guard let found = await TerminalImagePathResolver.resolution(of: image, in: folders) else {
                logger.debug("Terminal image path click: nothing printed to show")
                return
            }
            logger.info("Terminal image path click: found \(found.fileExists, privacy: .public)")
            handler.openImage(found.fileURL, fileExists: found.fileExists, action: action)
        }
    }
}
