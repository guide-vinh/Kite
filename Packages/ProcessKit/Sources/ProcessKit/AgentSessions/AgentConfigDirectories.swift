import Foundation

/// Where Claude Code and Codex keep their local session files (step 52, DECISIONS 2026-11-21 D1): the tools' own
/// variables from the resolved login-shell environment, else their default folder in the home folder.
public struct AgentConfigDirectories: Sendable, Equatable {
    /// Claude Code's config folder (`CLAUDE_CONFIG_DIR`, else `~/.claude`).
    public let claude: URL
    /// Codex's home folder (`CODEX_HOME`, else `~/.codex`).
    public let codex: URL

    static let claudeVariable = "CLAUDE_CONFIG_DIR"
    static let codexVariable = "CODEX_HOME"
    static let claudeDefaultFolder = ".claude"
    static let codexDefaultFolder = ".codex"
    private static let absolutePathPrefix = "/"

    public init(claude: URL, codex: URL) {
        self.claude = claude
        self.codex = codex
    }

    /// `environment` is the resolved login-shell environment; `homeDirectory` comes from `FileManager`.
    public init(environment: [String: String], homeDirectory: URL) {
        claude = Self.folder(
            environment[Self.claudeVariable],
            home: homeDirectory,
            defaultName: Self.claudeDefaultFolder
        )
        codex = Self.folder(environment[Self.codexVariable], home: homeDirectory, defaultName: Self.codexDefaultFolder)
    }

    /// An absolute `value`, else `home/defaultName`. A relative value is ignored: it would depend on Kite's own folder.
    private static func folder(_ value: String?, home: URL, defaultName: String) -> URL {
        if let value, value.hasPrefix(absolutePathPrefix) {
            return URL(filePath: value, directoryHint: .isDirectory)
        }
        return home.appending(path: defaultName, directoryHint: .isDirectory)
    }
}
