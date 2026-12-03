/// What kind of repository-chosen code a `RepositoryCodeItem` is.
public enum RepositoryCodeKind: String, Sendable, Equatable, Codable {
    /// An executable file in the repository's hooks folder (`.git/hooks`, or the folder a repository-set
    /// `core.hooksPath` names), other than git's `*.sample` files. `name` is the file name (the hook's name).
    case hook
    /// `core.hooksPath` set in the repository's own config. `name` is the key, `value` the folder as configured.
    case hooksPath
    /// A config key in the repository's own config that names a command git runs (`gpg.program`, `merge.*.driver`,
    /// `filter.*.clean`, `diff.*.textconv`, …). `name` is the key as git lists it, `value` the command.
    case command

    /// Whether git skips it when `core.hooksPath` points at nothing.
    public var isHook: Bool {
        self != .command
    }
}
