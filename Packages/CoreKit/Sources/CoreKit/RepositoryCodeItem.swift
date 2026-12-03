/// One piece of code a repository chose that git may run during a command the user starts in Kite.
public struct RepositoryCodeItem: Sendable, Equatable, Hashable, Codable {
    public var kind: RepositoryCodeKind
    /// The hook's file name, or the config key (lower-cased section and variable, as `git config` lists it).
    public var name: String
    /// The configured value (a folder or a command); `nil` for a hook.
    public var value: String?

    public init(kind: RepositoryCodeKind, name: String, value: String? = nil) {
        self.kind = kind
        self.name = name
        self.value = value
    }
}
