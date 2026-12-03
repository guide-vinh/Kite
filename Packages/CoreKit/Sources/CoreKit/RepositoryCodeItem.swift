/// One piece of code a repository chose that git may run during a command the user starts in Kite.
public struct RepositoryCodeItem: Sendable, Equatable, Hashable, Codable {
    public var kind: RepositoryCodeKind
    /// The hook's file name, or the config key (lower-cased section and variable, as `git config` lists it).
    public var name: String
    /// The configured value (a folder or a command); `nil` for a hook.
    public var value: String?
    /// A hook's content: `sha256:<hex>` of its bytes, or `size:<bytes>:mtime:<seconds>` for a file over the read cap.
    /// Part of the report's fingerprint (a hook edited in place asks again), never shown. `nil` for config keys.
    public var contentDigest: String?

    public init(kind: RepositoryCodeKind, name: String, value: String? = nil, contentDigest: String? = nil) {
        self.kind = kind
        self.name = name
        self.value = value
        self.contentDigest = contentDigest
    }
}
