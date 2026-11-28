import CoreKit
import Foundation

/// Why the Find in Files preview shows a message instead of code.
enum FindPreviewNotice: Equatable, Sendable {
    /// No result line is selected.
    case noSelection
    /// The file may hold secrets (`ProjectPathRules.isSensitive`): never read for a preview.
    case unavailable
    /// The file is not text.
    case binary
    /// The file is larger than the editor loads (`Limits.maxLoadableFileSize`).
    case tooLarge
    /// The match line is no longer in the file (it changed since the search).
    case lineGone
    /// Reading the file failed; the message words the error in the same language.
    case failed(TextFileError)

    /// Whether the pane shows the message: "Select a result to preview it" only while there is a result to select
    /// (UX2-33: under an empty list, or an invalid pattern, it pointed at nothing); the pane stays, blank.
    func isShown(hasResults: Bool) -> Bool {
        self != .noSelection || hasResults
    }

    /// The message (`Search` table).
    func text(bundle: Bundle = .main, locale: Locale = .current) -> String {
        let table = "Search"
        switch self {
        case .noSelection:
            return String(localized: "findPopup.preview.noSelection", table: table, bundle: bundle, locale: locale)
        case .unavailable:
            return String(localized: "findPopup.preview.unavailable", table: table, bundle: bundle, locale: locale)
        case .binary:
            return String(localized: "findPopup.preview.binary", table: table, bundle: bundle, locale: locale)
        case .tooLarge:
            return String(localized: "findPopup.preview.tooLarge", table: table, bundle: bundle, locale: locale)
        case .lineGone:
            return String(localized: "findPopup.preview.lineGone", table: table, bundle: bundle, locale: locale)
        case let .failed(error):
            let reason = error.message(locale: locale)
            return String(
                localized: "findPopup.preview.failed", defaultValue: "Couldn't read the file. \(reason)",
                table: table, bundle: bundle, locale: locale
            )
        }
    }
}
