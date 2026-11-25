import Foundation

/// The renamed Info.plist plus what the source declared (the executable file to rename, the id it had).
public struct PlistRenameResult: Sendable, Equatable {
    public let data: Data
    public let sourceExecutable: String
    public let sourceBundleID: String

    public init(data: Data, sourceExecutable: String, sourceBundleID: String) {
        self.data = data
        self.sourceExecutable = sourceExecutable
        self.sourceBundleID = sourceBundleID
    }
}
