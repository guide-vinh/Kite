import CoreKit
import Foundation

/// Pure helpers of `RepositoryFilterGuard`: which filter drivers a repository configures itself, which index entries
/// are submodules, and the environment that switches those drivers off.
///
/// A filter driver (`filter.<name>.clean` / `.smudge` / `.process`) is a shell command git runs on file content when a
/// `.gitattributes` line names it — also during `git status`, `git diff` and `git add` of a stat-dirty file. A folder's
/// own `.git/config` must never make Kite run a command, so every driver defined in a repository-controlled scope is
/// overridden with empty commands. Drivers defined only in the user's global or system config (e.g. Git LFS installed
/// with `git lfs install`) or on the command line are the user's own and keep working.
enum GitFilterConfig {
    static let sectionPrefix = "filter."
    static let keySeparator = Character(".")
    /// Scopes the user controls (`git config --show-scope`). `command` is `-c` and `GIT_CONFIG_COUNT` from the user's
    /// shell. Everything else (`local`, `worktree`, files they include, unknown future scopes) is the repository's.
    static let trustedScopes: Set<String> = ["system", "global", "command"]
    /// The overrides per driver: no clean, smudge or long-running process command, and not required, so git does not
    /// fail on the missing command but passes the content through unchanged.
    static let neutralValues = [("clean", ""), ("smudge", ""), ("process", ""), ("required", "false")]
    static let countVariable = "GIT_CONFIG_COUNT"
    static let keyVariablePrefix = "GIT_CONFIG_KEY_"
    static let valueVariablePrefix = "GIT_CONFIG_VALUE_"
    static let terminator = UInt8(ascii: "\0")
    /// `git ls-files --stage`: `<mode> SP <object> SP <stage> TAB <path>`.
    static let gitlinkMode = Array("160000 ".utf8)
    static let stagePathSeparator = UInt8(ascii: "\t")

    /// The standard Git LFS driver as `git lfs install` writes it (variable → value). A repository-scoped driver whose
    /// every repository-scoped key is one of these exactly is kept: `git lfs install --local` writes them into
    /// `.git/config`, and switching them off would make Kite's status and diff disagree with git in a terminal. They
    /// run `git-lfs` as found on the user's own `PATH`, nothing the folder chose. Any other value is switched off.
    static let standardLFSValues: [String: Set<String>] = [
        "clean": ["git-lfs clean -- %f"],
        "smudge": ["git-lfs smudge -- %f"],
        "process": ["git-lfs filter-process"],
        "required": ["true", "false"],
    ]
    static let keyValueSeparator = UInt8(ascii: "\n")

    /// Driver names to switch off: those with at least one key in a repository-controlled scope that is not a standard
    /// Git LFS value (`standardLFSValues`), from `git config --show-scope -z --get-regexp '^filter\.'`
    /// (NUL-terminated `<scope>` and `<key>\n<value>` fields; a key without a value has no newline).
    /// - Throws: `.parseFailed` for output that is not such pairs, or a key that is not valid UTF-8 (it could not be
    ///   overridden exactly, so the command is not run at all).
    static func untrustedFilterNames(_ output: [UInt8]) throws(GitError) -> Set<String> {
        let fields = try PorcelainV2Framing.entries(output)
        guard fields.count.isMultiple(of: 2) else { throw .parseFailed(detail: "config scope list not paired") }
        var names: Set<String> = []
        for pair in stride(from: 0, to: fields.count, by: 2) {
            let entry = fields[pair + 1]
            let keyEnd = entry.firstIndex(of: keyValueSeparator) ?? entry.endIndex
            guard let scope = String(bytes: fields[pair], encoding: .utf8),
                  let key = String(bytes: entry[..<keyEnd], encoding: .utf8)
            else { throw .parseFailed(detail: "config key not UTF-8") }
            guard !trustedScopes.contains(scope), let name = filterName(key) else { continue }
            let value = keyEnd < entry.endIndex ? String(bytes: entry[(keyEnd + 1)...], encoding: .utf8) : nil
            if !isStandardLFS(key: key, value: value) {
                names.insert(name)
            }
        }
        return names
    }

    /// Whether `value` is the standard Git LFS value of the key's variable (lower-cased by git).
    static func isStandardLFS(key: String, value: String?) -> Bool {
        guard let value, let separator = key.lastIndex(of: keySeparator) else { return false }
        let variable = String(key[key.index(after: separator)...])
        return standardLFSValues[variable]?.contains(value) == true
    }

    /// `<name>` of `filter.<name>.<variable>` (the name may contain dots); `nil` for a key without a name.
    static func filterName(_ key: String) -> String? {
        guard key.hasPrefix(sectionPrefix),
              let last = key.lastIndex(of: keySeparator)
        else { return nil }
        let start = key.index(key.startIndex, offsetBy: sectionPrefix.count)
        guard start < last else { return nil }
        return String(key[start ..< last])
    }

    /// Paths of the submodule entries (mode 160000) in `git ls-files -z --stage` output.
    static func gitlinkPaths(_ output: [UInt8]) throws(GitError) -> [GitRepositoryPath] {
        var paths: [GitRepositoryPath] = []
        for entry in try PorcelainV2Framing.entries(output) where entry.starts(with: gitlinkMode) {
            guard let separator = entry.firstIndex(of: stagePathSeparator), separator < entry.endIndex - 1 else {
                throw .parseFailed(detail: "ls-files stage entry without path")
            }
            paths.append(GitRepositoryPath(bytes: Array(entry[(separator + 1)...])))
        }
        return paths
    }

    /// `GIT_CONFIG_COUNT` / `GIT_CONFIG_KEY_<n>` / `GIT_CONFIG_VALUE_<n>` variables overriding every driver in
    /// `names`, numbered after the `inheritedCount` entries the user's own environment already has. Environment
    /// config, unlike `-c`, takes the key verbatim, so a name containing `=` is overridden exactly; git passes it on to
    /// the `git` processes it starts in submodules. Empty when `names` is empty.
    static func neutralizingEnvironment(_ names: [String], inheritedCount: Int) -> [String: String] {
        guard !names.isEmpty else { return [:] }
        var variables: [String: String] = [:]
        var index = inheritedCount
        for name in names {
            for (variable, value) in neutralValues {
                variables[keyVariablePrefix + String(index)] = sectionPrefix + name + String(keySeparator) + variable
                variables[valueVariablePrefix + String(index)] = value
                index += 1
            }
        }
        variables[countVariable] = String(index)
        return variables
    }
}
