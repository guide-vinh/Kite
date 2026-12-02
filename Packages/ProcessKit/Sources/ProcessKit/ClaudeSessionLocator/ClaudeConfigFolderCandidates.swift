import Foundation

/// The candidate Claude Code config folders in the order they are tried (CHATVIEW, design §2), each once. Pure.
enum ClaudeConfigFolderCandidates {
    static let defaultFolderName = ".claude"

    /// The Settings override, the process's own `CLAUDE_CONFIG_DIR`, Kite's login-shell value, then `~/.claude`;
    /// a folder already listed (same standardized path, with or without a trailing `/`) is left out.
    static func ordered(override: URL?, processFolder: URL?, loginShellFolder: URL, homeDirectory: URL) -> [URL] {
        let all = [override, processFolder, loginShellFolder]
            + [homeDirectory.appending(path: defaultFolderName, directoryHint: .isDirectory)]
        var seen: Set<String> = []
        return all.compactMap(\.self).filter { seen.insert(key(for: $0)).inserted }
    }

    private static func key(for folder: URL) -> String {
        let path = folder.standardizedFileURL.path(percentEncoded: false)
        return path.count > 1 && path.hasSuffix("/") ? String(path.dropLast()) : path
    }
}
