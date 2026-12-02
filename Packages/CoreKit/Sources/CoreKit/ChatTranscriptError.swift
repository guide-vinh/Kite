import Foundation

/// Why a session transcript, or a part of it, could not be read for the Chat view.
public enum ChatTranscriptError: Error, LocaleMessageError, Equatable, Sendable {
    /// The file does not exist.
    case notFound(path: String)
    /// The file exists but this user may not read it.
    case permissionDenied(path: String)
    /// Reading failed for another reason (I/O, not a regular file).
    case unreadable(path: String)
    /// The file was deleted or renamed while the Chat view was open.
    case fileRemoved(path: String)
    /// A referenced image or tool result is no longer where it was (the file changed, or no file is open).
    case contentUnavailable

    /// The path shown to the user, with the home folder abbreviated to `~`; empty for `contentUnavailable`.
    var displayPath: String {
        switch self {
        case let .notFound(path), let .permissionDenied(path), let .unreadable(path), let .fileRemoved(path):
            (path as NSString).abbreviatingWithTildeInPath
        case .contentUnavailable:
            ""
        }
    }

    /// The String Catalog key (`%@` = path). Exposed to tests so every case can be checked in every language.
    var localizationKey: String {
        switch self {
        case .notFound: "chatTranscript.error.notFound %@"
        case .permissionDenied: "chatTranscript.error.permissionDenied %@"
        case .unreadable: "chatTranscript.error.unreadable %@"
        case .fileRemoved: "chatTranscript.error.fileRemoved %@"
        case .contentUnavailable: "chatTranscript.error.contentUnavailable"
        }
    }

    public var errorDescription: String? {
        message(bundle: .module, locale: .current)
    }

    /// The message in `locale`'s language, for a view that passes its `\.locale`.
    public func message(locale: Locale) -> String {
        message(bundle: CoreKitLanguageBundle.bundle(for: locale), locale: locale)
    }

    private func message(bundle: Bundle, locale: Locale) -> String {
        let path = displayPath
        return switch self {
        case .notFound:
            String(
                localized: "chatTranscript.error.notFound \(path)",
                table: Self.table,
                bundle: bundle,
                locale: locale
            )
        case .permissionDenied:
            String(
                localized: "chatTranscript.error.permissionDenied \(path)",
                table: Self.table, bundle: bundle, locale: locale
            )
        case .unreadable:
            String(
                localized: "chatTranscript.error.unreadable \(path)", table: Self.table, bundle: bundle, locale: locale
            )
        case .fileRemoved:
            String(
                localized: "chatTranscript.error.fileRemoved \(path)", table: Self.table, bundle: bundle, locale: locale
            )
        case .contentUnavailable:
            String(
                localized: "chatTranscript.error.contentUnavailable", table: Self.table, bundle: bundle, locale: locale
            )
        }
    }

    private static let table = "ChatErrors"
}
