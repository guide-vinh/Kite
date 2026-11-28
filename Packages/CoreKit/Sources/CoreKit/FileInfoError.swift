import Foundation

/// Why a file's details could not be shown.
public enum FileInfoError: Error, LocaleMessageError, Equatable, Sendable {
    /// The attributes of `path` could not be read (missing, permission denied, ...).
    case unreadable(path: String)

    /// The path shown to the user, with the home folder abbreviated to `~`.
    var displayPath: String {
        switch self {
        case let .unreadable(path):
            (path as NSString).abbreviatingWithTildeInPath
        }
    }

    /// The String Catalog key used by `errorDescription` (`%@` = path). Exposed to tests so every case can be
    /// checked in every language.
    var localizationKey: String {
        switch self {
        case .unreadable: "fileInfo.error.unreadable %@"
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
        case .unreadable:
            String(
                localized: "fileInfo.error.unreadable \(path)",
                table: "FileSystemErrors", bundle: bundle, locale: locale
            )
        }
    }
}
