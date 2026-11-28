import Foundation

/// Why one manifest file gave no tasks. `path` is relative to the project root.
public enum ProjectTaskError: Error, LocaleMessageError, Equatable, Sendable {
    /// The file exists but could not be read (permission denied, a folder, ...).
    case unreadable(path: String)
    /// The file is larger than the detector's size cap and was not read.
    case tooLarge(path: String)
    /// `package.json` is not a JSON object, or its `scripts` entry is not an object.
    case invalidPackageJSON(path: String)

    /// The manifest's path relative to the project root, as shown to the user.
    public var path: String {
        switch self {
        case let .unreadable(path), let .tooLarge(path), let .invalidPackageJSON(path): path
        }
    }

    /// The String Catalog key used by `errorDescription` (`%@` = path). Exposed to tests so every case can be
    /// checked in every language.
    var localizationKey: String {
        switch self {
        case .unreadable: "projectTask.error.unreadable %@"
        case .tooLarge: "projectTask.error.tooLarge %@"
        case .invalidPackageJSON: "projectTask.error.invalidPackageJSON %@"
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
        let path = path
        return switch self {
        case .unreadable:
            String(
                localized: "projectTask.error.unreadable \(path)",
                table: "ProjectTaskErrors", bundle: bundle, locale: locale
            )
        case .tooLarge:
            String(
                localized: "projectTask.error.tooLarge \(path)",
                table: "ProjectTaskErrors", bundle: bundle, locale: locale
            )
        case .invalidPackageJSON:
            String(
                localized: "projectTask.error.invalidPackageJSON \(path)", table: "ProjectTaskErrors", bundle: bundle,
                locale: locale
            )
        }
    }
}
