import CoreKit
import Foundation

/// The project's file watcher could not start (FR-TREE-10): the banner says so, with the folder's path as people read
/// it (`Project.displayPath`: `~` for the home folder, no trailing slash), and offers Retry.
struct WatchFailure: Sendable, Equatable {
    /// The project folder that could not be watched.
    let root: URL
    /// What the watcher threw.
    let error: FileSystemError

    /// "Changes in “~/Developer/Kite” can’t be watched." (`.notFound`, `.notADirectory`: the error's own message.)
    /// `bundle` selects the string table (the view passes its `\.locale`'s `.lproj`, `LocalizedBundle`); `home` is the
    /// folder shown as `~`.
    func message(
        home: URL = FileManager.default.homeDirectoryForCurrentUser,
        bundle: Bundle = .main,
        locale: Locale = .current
    ) -> String {
        guard case .watchFailed = error else {
            // The folder is gone or no longer a folder: the file system message says which.
            return error.errorDescription ?? error.localizedDescription
        }
        let path = Project(url: root).displayPath(home: home)
        return String(
            localized: "workspace.watchFailed",
            defaultValue: "Changes in “\(path)” can’t be watched.",
            table: "Workspace",
            bundle: bundle,
            locale: locale
        )
    }

    /// The banner's Retry button title.
    static func retryTitle(bundle: Bundle = .main, locale: Locale = .current) -> String {
        String(localized: "workspace.watchFailed.retry", table: "Workspace", bundle: bundle, locale: locale)
    }
}
