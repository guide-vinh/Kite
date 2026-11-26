import Foundation

/// The one place that names the renamed copy of Kite the live checks run against (brief LC1). Every path, plist key and
/// guard of the harness is derived from these values.
public struct CopyIdentity: Sendable, Equatable {
    /// The user's own Kite. The harness must never address, rename to, or clean up anything of this id.
    public let protectedBundleID: String
    /// Appended to `protectedBundleID` to form the copy's bundle id.
    public let bundleIDSuffix: String
    public let bundleID: String
    public let executableName: String
    public let bundleName: String
    public let displayName: String
    /// Folder name of the copy (`<executableName>.app`).
    public let appFolderName: String

    public init() {
        protectedBundleID = "com.kite.app"
        bundleIDSuffix = ".agentcheck"
        bundleID = protectedBundleID + bundleIDSuffix
        executableName = "KiteAgentCheck"
        bundleName = executableName
        displayName = executableName
        appFolderName = executableName + ".app"
    }

    /// `true` for the copy's id only; `false` for the user's id and anything else.
    public func isCopy(bundleID candidate: String?) -> Bool {
        candidate == bundleID
    }
}
