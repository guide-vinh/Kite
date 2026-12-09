import CoreKit
import Foundation

/// Why Window → Coordinator used the default hub instead of the stored folder (S53): shown once, in the hub window's
/// banner (non-modal, dismissable), when the coordinator starts there.
enum CoordinatorHubNotice: Error, LocaleMessageError, Equatable {
    /// The stored folder is a project (its own `CLAUDE.md`, no hub marker): left untouched.
    case storedFolderIsProject(path: String, hub: String)
    /// The stored folder no longer exists.
    case storedFolderMissing(path: String, hub: String)

    var errorDescription: String? {
        message(bundle: .main, locale: .current)
    }

    /// The notice in `locale`'s language (the banner's `\.locale`).
    func message(locale: Locale) -> String {
        message(bundle: LocalizedBundle.bundle(for: locale), locale: locale)
    }

    private func message(bundle: Bundle, locale: Locale) -> String {
        switch self {
        case let .storedFolderIsProject(path, hub):
            String(
                localized: "coordinator.notice.storedIsProject",
                defaultValue: """
                “\(Self.display(path))” is a project, not the coordinator hub, so Kite left it untouched and uses \
                “\(Self.display(hub))” instead.
                """,
                bundle: bundle, locale: locale
            )
        case let .storedFolderMissing(path, hub):
            String(
                localized: "coordinator.notice.storedMissing",
                defaultValue: "“\(Self.display(path))” no longer exists, so Kite uses “\(Self.display(hub))” instead.",
                bundle: bundle, locale: locale
            )
        }
    }

    private static func display(_ path: String) -> String {
        (path as NSString).abbreviatingWithTildeInPath
    }
}
