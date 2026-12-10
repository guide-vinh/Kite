import CoreKit
import Foundation

/// What went wrong with Send to Coordinator… (G9), shown in the window's banner. Paths are shown with `~`.
enum HubHandoffError: Error, LocaleMessageError, Equatable {
    /// The stored hub folder is gone, or is a project rather than the hub: nothing was written.
    case hubNotReady(path: String)
    /// A file with the handoff's name appeared after the sheet showed it: it was left as it is, nothing was typed.
    case fileExists(path: String)
    /// No free name among `Limits.hubHandoffNameAttempts` in the handoff folder.
    case noFreeName(folder: String)
    /// The folder or the file could not be written; `reason` is the system's text (in the process's language).
    case writeFailed(path: String, reason: String)
    /// The file is saved, but Claude Code did not run in the coordinator's tab in time, so the line was not typed.
    case notTyped(path: String)

    var errorDescription: String? {
        message(bundle: .main, locale: .current)
    }

    /// The message in `locale`'s language (the banner's `\.locale`).
    func message(locale: Locale) -> String {
        message(bundle: LocalizedBundle.bundle(for: locale), locale: locale)
    }

    private func message(bundle: Bundle, locale: Locale) -> String {
        switch self {
        case let .hubNotReady(path):
            String(
                localized: "terminal.handoff.error.hubNotReady \(Self.display(path))",
                table: "Terminal", bundle: bundle, locale: locale
            )
        case let .fileExists(path):
            String(
                localized: "terminal.handoff.error.fileExists \(Self.display(path))",
                table: "Terminal", bundle: bundle, locale: locale
            )
        case let .noFreeName(folder):
            String(
                localized: "terminal.handoff.error.noFreeName \(Self.display(folder))",
                table: "Terminal", bundle: bundle, locale: locale
            )
        case let .writeFailed(path, reason):
            String(
                localized: "terminal.handoff.error.writeFailed \(Self.display(path)) \(reason)",
                table: "Terminal", bundle: bundle, locale: locale
            )
        case let .notTyped(path):
            String(
                localized: "terminal.handoff.error.notTyped \(Self.display(path))",
                table: "Terminal", bundle: bundle, locale: locale
            )
        }
    }

    private static func display(_ path: String) -> String {
        (path as NSString).abbreviatingWithTildeInPath
    }
}
