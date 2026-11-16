import Foundation

/// Whether a process is the Codex CLI, from its resolved executable path (`proc_pidpath`; step 50 A8).
///
/// Rule: some path component equals `codex`, ignoring case, as `ClaudeExecutableRule` does for `claude`. This covers
/// - the npm package, whose launcher (`node …/bin/codex.js`) runs the native binary
///   `…/node_modules/@openai/codex/vendor/<target triple>/codex/codex` in the same process group;
/// - Homebrew: the formula's `…/Cellar/codex/<version>/bin/codex` and the cask's `…/Caskroom/codex/<version>/…`,
///   whatever the binary's own file name.
///
/// Only the path is read, never the arguments; the path is never logged.
enum CodexExecutableRule {
    /// The path component (and executable name) of the Codex CLI.
    static let component = "codex"

    private static let separator: Character = "/"

    /// Whether `path` (a resolved executable path, or a bare executable name) names the Codex CLI.
    static func isCodex(executablePath path: String) -> Bool {
        path.split(separator: separator).contains { part in
            part.caseInsensitiveCompare(component) == .orderedSame
        }
    }
}
