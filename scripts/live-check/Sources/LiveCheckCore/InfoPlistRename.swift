import Foundation

/// Renames an app's Info.plist for the copy: sets `CFBundleIdentifier`, `CFBundleExecutable`, `CFBundleName` and
/// `CFBundleDisplayName` from `CopyIdentity`, turns Sparkle's automatic checks and updates off
/// (`CopyUpdaterSettings.infoPlistValues`, brief LC2-p5; `SUFeedURL` and `SUPublicEDKey` stay), keeps every other key
/// and the plist's format (XML or binary).
public struct InfoPlistRename: Sendable {
    public static let identifierKey = "CFBundleIdentifier"
    public static let executableKey = "CFBundleExecutable"
    public static let nameKey = "CFBundleName"
    public static let displayNameKey = "CFBundleDisplayName"

    public let identity: CopyIdentity

    public init(identity: CopyIdentity) {
        self.identity = identity
    }

    public func rename(_ source: Data) throws -> PlistRenameResult {
        var format = PropertyListSerialization.PropertyListFormat.xml
        let object: Any
        do {
            object = try PropertyListSerialization.propertyList(from: source, options: [], format: &format)
        } catch {
            throw InfoPlistRenameError.unreadablePlist(error.localizedDescription)
        }
        guard var dictionary = object as? [String: Any] else { throw InfoPlistRenameError.notADictionary }
        guard let executable = dictionary[Self.executableKey] as? String, !executable.isEmpty else {
            throw InfoPlistRenameError.missingExecutable
        }
        guard let sourceID = dictionary[Self.identifierKey] as? String, !sourceID.isEmpty else {
            throw InfoPlistRenameError.missingIdentifier
        }
        try validate(resultID: identity.bundleID, sourceID: sourceID)
        dictionary[Self.identifierKey] = identity.bundleID
        dictionary[Self.executableKey] = identity.executableName
        dictionary[Self.nameKey] = identity.bundleName
        dictionary[Self.displayNameKey] = identity.displayName
        for (key, value) in CopyUpdaterSettings.infoPlistValues {
            dictionary[key] = value
        }
        let data: Data
        do {
            data = try PropertyListSerialization.data(fromPropertyList: dictionary, format: format, options: 0)
        } catch {
            throw InfoPlistRenameError.unwritablePlist(error.localizedDescription)
        }
        return PlistRenameResult(data: data, sourceExecutable: executable, sourceBundleID: sourceID)
    }

    /// The result is never the user's id, and differs from the source id unless the source already is the copy
    /// (re-preparing from an earlier copy is allowed).
    public func validate(resultID: String, sourceID: String) throws {
        guard resultID != identity.protectedBundleID else {
            throw InfoPlistRenameError.resultIsProtected(resultID)
        }
        guard resultID != sourceID || sourceID == identity.bundleID else {
            throw InfoPlistRenameError.resultEqualsSource(sourceID)
        }
    }
}
