import Foundation

/// Why an Info.plist could not be renamed for the copy.
public enum InfoPlistRenameError: Error, Equatable, LocalizedError {
    case unreadablePlist(String)
    case notADictionary
    case missingExecutable
    case missingIdentifier
    case resultIsProtected(String)
    case resultEqualsSource(String)
    case unwritablePlist(String)

    public var errorDescription: String? {
        switch self {
        case let .unreadablePlist(detail): "Info.plist is unreadable: \(detail)"
        case .notADictionary: "Info.plist is not a dictionary"
        case .missingExecutable: "Info.plist has no CFBundleExecutable"
        case .missingIdentifier: "Info.plist has no CFBundleIdentifier"
        case let .resultIsProtected(id): "refusing: the renamed bundle id would be the user's id \(id)"
        case let .resultEqualsSource(id): "refusing: the renamed bundle id equals the source id \(id)"
        case let .unwritablePlist(detail): "Info.plist could not be written: \(detail)"
        }
    }
}
