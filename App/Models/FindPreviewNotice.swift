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
    /// Reading the file failed; `reason` is the error's description.
    case failed(reason: String)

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
        case let .failed(reason):
            return String(
                localized: "findPopup.preview.failed", defaultValue: "Couldn't read the file. \(reason)",
                table: table, bundle: bundle, locale: locale
            )
        }
    }
}
