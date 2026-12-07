import Foundation

/// Finds the user's effective status line, reading only the `statusLine` key. Shared by the app (at launch) and the
/// recorder (at each run, so `/statusline` and an edited settings file work in a running session).
public enum StatusLineResolver {
    /// Claude Code's own limit for a `--settings` file; a bigger settings file is not read.
    static let maxFileBytes = 2 * 1024 * 1024

    public static func resolve(_ files: StatusLineSettingsFiles) -> StatusLineResolution {
        for file in files.urls {
            switch fields(in: file) {
            case .notConfigured: continue
            case let resolution: return resolution
            }
        }
        return .notConfigured
    }

    private static func fields(in file: URL) -> StatusLineResolution {
        let path = file.path(percentEncoded: false)
        var info = stat()
        guard stat(path, &info) == 0 else {
            return errno == ENOENT || errno == ENOTDIR ? .notConfigured : .unreadable
        }
        guard info.st_mode & S_IFMT == S_IFREG, info.st_size <= maxFileBytes else {
            return .unreadable
        }
        do {
            let data = try Data(contentsOf: file)
            guard data.contains(where: { !StatusLineASCII.isWhitespace($0) }) else {
                return .notConfigured // An empty file sets nothing.
            }
            guard let fields = try JSONDecoder().decode(StatusLineSettings.self, from: data).statusLine else {
                return .notConfigured
            }
            return StatusLineConfiguration(fields: fields).map(StatusLineResolution.configured) ?? .unreadable
        } catch {
            return .unreadable // Not logged: the recorder has no log, and the app logs the outcome.
        }
    }
}
