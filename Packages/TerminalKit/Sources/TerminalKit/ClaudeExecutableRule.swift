import Foundation

/// Whether a process is the Claude Code CLI, from its resolved executable path (`proc_pidpath`).
///
/// Rule: some path component equals `claude`, ignoring case. This covers
/// - an executable whose file name is `claude` (e.g. the Homebrew cask, `…/Caskroom/claude-code/<version>/claude`);
/// - the native installer, whose `~/.local/bin/claude` link resolves to `~/.local/share/claude/versions/<version>`.
///
/// Not covered: an npm install runs as `node …/claude-code/cli.js`; telling it apart needs the process arguments
/// (`sysctl(KERN_PROCARGS2)`), which Kite does not read. The Claude desktop app
/// (`/Applications/Claude.app/Contents/MacOS/Claude`) matches through its file name `Claude`, as with the file-name
/// rule before; `Claude.app` itself is not a `claude` component. It is a foreground job only when started from the
/// shell.
enum ClaudeExecutableRule {
    /// The path component (and executable name) of the Claude Code CLI.
    static let component = "claude"

    private static let separator: Character = "/"

    /// Whether `path` (a resolved executable path, or a bare executable name) names the Claude Code CLI.
    static func isClaude(executablePath path: String) -> Bool {
        path.split(separator: separator).contains { part in
            part.caseInsensitiveCompare(component) == .orderedSame
        }
    }
}
