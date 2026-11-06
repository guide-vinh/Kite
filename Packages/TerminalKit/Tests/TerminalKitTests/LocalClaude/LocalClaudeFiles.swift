#if KITE_LOCAL_RECORDINGS
    import Darwin
    import Foundation

    /// File access of the local Claude targets (brief T16 B4): owner-only folders (0700) and files (0600) that never
    /// follow a symlink.
    enum LocalClaudeFiles {
        static let fileMode: mode_t = 0o600
        static let folderMode: mode_t = 0o700

        static func read(_ url: URL) throws -> String {
            do {
                return try String(contentsOf: url, encoding: .utf8)
            } catch {
                throw LocalClaudeError.unreadable(file: url.lastPathComponent)
            }
        }

        /// Creates `url` (one level, mode 0700) unless it already is a folder.
        static func ensureFolder(_ url: URL) throws {
            let path = url.path(percentEncoded: false)
            var isDirectory: ObjCBool = false
            if FileManager.default.fileExists(atPath: path, isDirectory: &isDirectory), isDirectory.boolValue {
                return
            }
            guard mkdir(path, folderMode) == 0 else {
                throw LocalClaudeError.writeFailed(file: url.lastPathComponent, call: "mkdir", errno: errno)
            }
        }

        /// Writes `text` to `url`, replacing a regular file, mode 0600 whatever the umask; refuses a symlink.
        static func write(_ text: String, to url: URL) throws {
            let name = url.lastPathComponent
            let descriptor = open(
                url.path(percentEncoded: false), O_WRONLY | O_CREAT | O_TRUNC | O_CLOEXEC | O_NOFOLLOW, fileMode
            )
            guard descriptor >= 0 else {
                throw LocalClaudeError.writeFailed(file: name, call: "open", errno: errno)
            }
            defer { close(descriptor) }
            guard fchmod(descriptor, fileMode) == 0 else {
                throw LocalClaudeError.writeFailed(file: name, call: "fchmod", errno: errno)
            }
            var bytes = Array(text.utf8)[...]
            while !bytes.isEmpty {
                let written = bytes.withUnsafeBytes { Darwin.write(descriptor, $0.baseAddress, $0.count) }
                guard written > 0 else {
                    throw LocalClaudeError.writeFailed(file: name, call: "write", errno: errno)
                }
                bytes = bytes.dropFirst(written)
            }
        }
    }
#endif
