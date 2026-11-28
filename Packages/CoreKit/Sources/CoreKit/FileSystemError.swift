import Foundation

/// Errors from directory listing, file watching and file operations (create, rename, move to Trash).
public enum FileSystemError: Error, LocaleMessageError, Equatable, Sendable {
    case notFound(URL)
    case permissionDenied(URL)
    case notADirectory(URL)
    /// Any other Cocoa/POSIX error; `code` is the `NSError` code.
    case readFailed(URL, code: Int)
    /// The file system event stream could not be created or started.
    case watchFailed(URL)
    /// The name can't be used for a file or folder (see `FileNameValidator`).
    case invalidName(String)
    /// An item with the destination name already exists.
    case nameTaken(URL)
    /// The item (or its folder) lies outside the project folder; nothing was changed.
    case outsideProject(URL)
    /// The project folder itself can't be renamed or moved to the Trash.
    case projectRootNotModifiable(URL)
    /// Creating or renaming failed for another reason; `code` is the `NSError`/POSIX code.
    case writeFailed(URL, code: Int)
    /// Moving to the Trash failed for another reason; `code` is the `NSError` code.
    case trashFailed(URL, code: Int)

    /// The text shown in the message: the path, or the rejected name for `invalidName`.
    var displayPath: String {
        switch self {
        case let .notFound(url), let .permissionDenied(url), let .notADirectory(url),
             let .readFailed(url, _), let .watchFailed(url), let .nameTaken(url), let .outsideProject(url),
             let .projectRootNotModifiable(url), let .writeFailed(url, _), let .trashFailed(url, _):
            url.path(percentEncoded: false)
        case let .invalidName(name):
            name
        }
    }

    /// The String Catalog key used by `errorDescription` (`%@` = path or name, `%lld` = error code).
    /// Exposed to tests so every case can be checked in every language.
    var localizationKey: String {
        switch self {
        case .notFound: "fileSystem.error.notFound %@"
        case .permissionDenied: "fileSystem.error.permissionDenied %@"
        case .notADirectory: "fileSystem.error.notADirectory %@"
        case .readFailed: "fileSystem.error.readFailed %@ %lld"
        case .watchFailed: "fileSystem.error.watchFailed %@"
        case .invalidName: "fileSystem.error.invalidName %@"
        case .nameTaken: "fileSystem.error.nameTaken %@"
        case .outsideProject: "fileSystem.error.outsideProject %@"
        case .projectRootNotModifiable: "fileSystem.error.projectRootNotModifiable %@"
        case .writeFailed: "fileSystem.error.writeFailed %@ %lld"
        case .trashFailed: "fileSystem.error.trashFailed %@ %lld"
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
                localized: "fileSystem.error.notFound \(path)",
                table: "FileSystemErrors", bundle: bundle, locale: locale
            )
        case .permissionDenied:
            String(
                localized: "fileSystem.error.permissionDenied \(path)",
                table: "FileSystemErrors", bundle: bundle, locale: locale
            )
        case .notADirectory:
            String(
                localized: "fileSystem.error.notADirectory \(path)",
                table: "FileSystemErrors", bundle: bundle, locale: locale
            )
        case let .readFailed(_, code):
            String(
                localized: "fileSystem.error.readFailed \(path) \(code)",
                table: "FileSystemErrors", bundle: bundle, locale: locale
            )
        case .watchFailed:
            String(
                localized: "fileSystem.error.watchFailed \(path)",
                table: "FileSystemErrors", bundle: bundle, locale: locale
            )
        default:
            operationMessage(path: path, bundle: bundle, locale: locale)
        }
    }

    /// Messages of the file operation cases (create, rename, move to Trash).
    private func operationMessage(path: String, bundle: Bundle, locale: Locale) -> String {
        switch self {
        case .invalidName:
            String(
                localized: "fileSystem.error.invalidName \(path)",
                table: "FileSystemErrors", bundle: bundle, locale: locale
            )
        case .nameTaken:
            String(
                localized: "fileSystem.error.nameTaken \(path)",
                table: "FileSystemErrors", bundle: bundle, locale: locale
            )
        case .outsideProject:
            String(
                localized: "fileSystem.error.outsideProject \(path)",
                table: "FileSystemErrors", bundle: bundle, locale: locale
            )
        case .projectRootNotModifiable:
            String(
                localized: "fileSystem.error.projectRootNotModifiable \(path)",
                table: "FileSystemErrors",
                bundle: bundle,
                locale: locale
            )
        case let .writeFailed(_, code):
            String(
                localized: "fileSystem.error.writeFailed \(path) \(code)",
                table: "FileSystemErrors",
                bundle: bundle,
                locale: locale
            )
        case let .trashFailed(_, code):
            String(
                localized: "fileSystem.error.trashFailed \(path) \(code)",
                table: "FileSystemErrors",
                bundle: bundle,
                locale: locale
            )
        default:
            // Unreachable: the listing and watching cases are handled by `message(bundle:locale:)`. Reuse the
            // generic read message rather than trapping.
            String(
                localized: "fileSystem.error.readFailed \(path) \(0)",
                table: "FileSystemErrors", bundle: bundle, locale: locale
            )
        }
    }
}
