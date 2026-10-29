import Foundation

/// Errors from directory listing and file watching.
public enum FileSystemError: Error, LocalizedError, Equatable, Sendable {
    case notFound(URL)
    case permissionDenied(URL)
    case notADirectory(URL)
    /// Any other Cocoa/POSIX error; `code` is the `NSError` code.
    case readFailed(URL, code: Int)
    /// The file system event stream could not be created or started.
    case watchFailed(URL)

    /// The path shown to the user.
    var displayPath: String {
        switch self {
        case let .notFound(url), let .permissionDenied(url), let .notADirectory(url),
             let .readFailed(url, _), let .watchFailed(url):
            url.path(percentEncoded: false)
        }
    }

    /// The String Catalog key used by `errorDescription` (`%@` = path, `%lld` = error code).
    /// Exposed to tests so every case can be checked in every language.
    var localizationKey: String {
        switch self {
        case .notFound: "fileSystem.error.notFound %@"
        case .permissionDenied: "fileSystem.error.permissionDenied %@"
        case .notADirectory: "fileSystem.error.notADirectory %@"
        case .readFailed: "fileSystem.error.readFailed %@ %lld"
        case .watchFailed: "fileSystem.error.watchFailed %@"
        }
    }

    public var errorDescription: String? {
        let path = displayPath
        return switch self {
        case .notFound:
            String(localized: "fileSystem.error.notFound \(path)", table: "FileSystemErrors", bundle: .module)
        case .permissionDenied:
            String(localized: "fileSystem.error.permissionDenied \(path)", table: "FileSystemErrors", bundle: .module)
        case .notADirectory:
            String(localized: "fileSystem.error.notADirectory \(path)", table: "FileSystemErrors", bundle: .module)
        case let .readFailed(_, code):
            String(localized: "fileSystem.error.readFailed \(path) \(code)", table: "FileSystemErrors", bundle: .module)
        case .watchFailed:
            String(localized: "fileSystem.error.watchFailed \(path)", table: "FileSystemErrors", bundle: .module)
        }
    }
}
