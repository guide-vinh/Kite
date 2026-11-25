import Foundation

/// Why the cleanup refuses to delete a path.
public enum CleanupPathError: Error, Sendable, Equatable, LocalizedError {
    case protectedIdentifier(String)
    case notTheCopys(String)

    public var errorDescription: String? {
        switch self {
        case let .protectedIdentifier(path): "refusing to delete \(path): it names the user's Kite"
        case let .notTheCopys(path): "refusing to delete \(path): it is not one of the copy's paths"
        }
    }
}
