import Foundation

/// The last gate before the cleanup deletes anything. A path is refused when it contains the user's bundle id without
/// the copy's suffix right after it (so `com.kite.app`, `com.kite.app.plist` and `com.kite.app.savedState` are always
/// refused), and when its last component is neither the copy's app folder nor starts with the copy's bundle id.
public struct CleanupPathPolicy: Sendable {
    public let identity: CopyIdentity

    public init(identity: CopyIdentity) {
        self.identity = identity
    }

    public func validate(_ path: String) throws {
        if namesProtectedIdentifier(path) {
            throw CleanupPathError.protectedIdentifier(path)
        }
        let last = (path as NSString).lastPathComponent
        guard last == identity.appFolderName || last.hasPrefix(identity.bundleID) else {
            throw CleanupPathError.notTheCopys(path)
        }
    }

    public func isAllowed(_ path: String) -> Bool {
        do {
            try validate(path)
            return true
        } catch {
            return false
        }
    }

    private func namesProtectedIdentifier(_ path: String) -> Bool {
        var searchStart = path.startIndex
        while let range = path.range(of: identity.protectedBundleID, range: searchStart ..< path.endIndex) {
            if !path[range.upperBound...].hasPrefix(identity.bundleIDSuffix) {
                return true
            }
            searchStart = range.upperBound
        }
        return false
    }
}
