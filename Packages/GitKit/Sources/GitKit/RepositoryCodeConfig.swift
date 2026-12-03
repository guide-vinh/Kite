import CoreKit

/// Pure parsing for `CLIRepositoryCodeInspector`: which keys in a repository's own config name a command git runs
/// during the commands the user starts, and where its hooks come from.
///
/// Read from `git config --show-scope -z --get-regexp <keyPattern>`: NUL-terminated `<scope>` and `<key>\n<value>`
/// fields. Keys in the user's own scopes (`GitFilterConfig.trustedScopes`: system, global, command — `command` also
/// holds Kite's own `-c core.hooksPath=/dev/null`) are not listed.
enum RepositoryCodeConfig {
    static let hooksPathKey = "core.hookspath"
    static let filterPrefix = GitFilterConfig.sectionPrefix
    /// The keys whose value is a command git runs (git lists section and variable names lower-cased): the hooks
    /// folder; signing programs (`commit.gpgSign`); merge drivers; filter drivers (on add, checkout, stash);
    /// diff drivers (textconv, external diff command).
    static let keyPattern = "^(core\\.hookspath|gpg\\.program|gpg\\..+\\.program|gpg\\.ssh\\.defaultkeycommand"
        + "|merge\\..+\\.driver|filter\\..+\\.(clean|smudge|process)|diff\\..+\\.(textconv|command))$"
    static let arguments = ["--show-scope", "-z", "--get-regexp", keyPattern]

    /// Where the hooks git runs come from.
    enum HooksSource: Equatable {
        /// No `core.hooksPath`: the common git folder's `hooks`.
        case standard
        /// The user's own (global or system) `core.hooksPath` wins: the user's hooks, not the repository's.
        case user
        /// The repository's own `core.hooksPath` wins, as configured.
        case repository(String)
    }

    struct Parsed: Equatable {
        /// Repository-scoped command keys, one per key (the last value, as git uses), in order of first appearance.
        var commands: [RepositoryCodeItem]
        var hooks: HooksSource
    }

    /// - Throws: `.parseFailed` for output that is not scope / key-value pairs, or a field that is not UTF-8.
    static func parse(_ output: [UInt8]) throws(GitError) -> Parsed {
        let fields = try PorcelainV2Framing.entries(output)
        guard fields.count.isMultiple(of: 2) else { throw .parseFailed(detail: "config scope list not paired") }
        var commands: [RepositoryCodeItem] = []
        var hooks = HooksSource.standard
        for pair in stride(from: 0, to: fields.count, by: 2) {
            let entry = fields[pair + 1]
            let keyEnd = entry.firstIndex(of: GitFilterConfig.keyValueSeparator) ?? entry.endIndex
            guard let scope = String(bytes: fields[pair], encoding: .utf8),
                  let key = String(bytes: entry[..<keyEnd], encoding: .utf8)
            else { throw .parseFailed(detail: "config key not UTF-8") }
            let value = keyEnd < entry.endIndex ? String(bytes: entry[(keyEnd + 1)...], encoding: .utf8) ?? "" : ""
            let isUsers = GitFilterConfig.trustedScopes.contains(scope)
            if key == hooksPathKey {
                if scope != commandScope {
                    hooks = isUsers ? .user : .repository(value)
                }
                continue
            }
            guard !isUsers, !value.isEmpty, !isStandardLFS(key: key, value: value) else { continue }
            let item = RepositoryCodeItem(kind: .command, name: key, value: value)
            if let index = commands.firstIndex(where: { $0.name == key }) {
                commands[index] = item
            } else {
                commands.append(item)
            }
        }
        return Parsed(commands: commands, hooks: hooks)
    }

    /// `-c` and `GIT_CONFIG_COUNT` (Kite's own hooks override among them): never where the repository's hooks are.
    static let commandScope = "command"

    /// A standard Git LFS filter value (`GitFilterConfig.standardLFSValues`) runs `git-lfs` from the user's `PATH`,
    /// nothing the folder chose; Kite's background calls keep it on for the same reason.
    private static func isStandardLFS(key: String, value: String) -> Bool {
        key.hasPrefix(filterPrefix) && GitFilterConfig.isStandardLFS(key: key, value: value)
    }
}
