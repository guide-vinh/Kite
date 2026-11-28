import Foundation

/// Why a text file could not be loaded or saved.
public enum TextFileError: Error, LocaleMessageError, Equatable, Sendable {
    case notFound(path: String)
    /// Reading failed for a reason other than the ones below.
    case unreadable(path: String)
    case isDirectory(path: String)
    case writeFailed(path: String)
    /// The text has characters the file's encoding cannot hold. Not possible with the Unicode encodings supported
    /// today; kept for safety.
    case cannotEncode(path: String)
    case permissionDenied(path: String)
    /// Saving was refused because another program changed the file since the editor loaded or last saved it.
    case changedOnDisk(path: String)

    /// The file's path as given to the service.
    public var path: String {
        switch self {
        case let .notFound(path), let .unreadable(path), let .isDirectory(path),
             let .writeFailed(path), let .cannotEncode(path), let .permissionDenied(path),
             let .changedOnDisk(path):
            path
        }
    }

    /// The path shown to the user, with the home folder abbreviated to `~`.
    var displayPath: String {
        (path as NSString).abbreviatingWithTildeInPath
    }

    /// The String Catalog key used by `errorDescription` (`%@` = path). Exposed to tests so every case can be
    /// checked in every language.
    var localizationKey: String {
        switch self {
        case .notFound: "textFile.error.notFound %@"
        case .unreadable: "textFile.error.unreadable %@"
        case .isDirectory: "textFile.error.isDirectory %@"
        case .writeFailed: "textFile.error.writeFailed %@"
        case .cannotEncode: "textFile.error.cannotEncode %@"
        case .permissionDenied: "textFile.error.permissionDenied %@"
        case .changedOnDisk: "textFile.error.changedOnDisk %@"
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
                localized: "textFile.error.notFound \(path)",
                table: "TextFileErrors", bundle: bundle, locale: locale
            )
        case .unreadable:
            String(
                localized: "textFile.error.unreadable \(path)",
                table: "TextFileErrors", bundle: bundle, locale: locale
            )
        case .isDirectory:
            String(
                localized: "textFile.error.isDirectory \(path)",
                table: "TextFileErrors", bundle: bundle, locale: locale
            )
        case .writeFailed:
            String(
                localized: "textFile.error.writeFailed \(path)",
                table: "TextFileErrors", bundle: bundle, locale: locale
            )
        case .cannotEncode:
            String(
                localized: "textFile.error.cannotEncode \(path)",
                table: "TextFileErrors", bundle: bundle, locale: locale
            )
        case .permissionDenied:
            String(
                localized: "textFile.error.permissionDenied \(path)",
                table: "TextFileErrors", bundle: bundle, locale: locale
            )
        case .changedOnDisk:
            String(
                localized: "textFile.error.changedOnDisk \(path)",
                table: "TextFileErrors", bundle: bundle, locale: locale
            )
        }
    }
}
