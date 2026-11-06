#if KITE_LOCAL_RECORDINGS
    import Foundation

    /// The local Claude recordings folder (`recordings/claude`, brief T16 B4) named by `KITE_CLAUDE_RECORDINGS`, and
    /// its subfolders: `raw` (recorder output), `scrubbed` and `reports`.
    struct LocalClaudeFolder {
        static let variable = "KITE_CLAUDE_RECORDINGS"
        static let rawName = "raw"
        static let scrubbedName = "scrubbed"
        static let reportsName = "reports"
        static let recordingExtension = "termrec"
        static let reportExtension = "txt"

        let root: URL

        var raw: URL {
            root.appending(path: Self.rawName, directoryHint: .isDirectory)
        }

        var scrubbed: URL {
            root.appending(path: Self.scrubbedName, directoryHint: .isDirectory)
        }

        var reports: URL {
            root.appending(path: Self.reportsName, directoryHint: .isDirectory)
        }

        init(root: URL) {
            self.root = root
        }

        /// The folder named by `KITE_CLAUDE_RECORDINGS` in `environment`; it must exist.
        static func fromEnvironment(_ environment: [String: String]) throws -> LocalClaudeFolder {
            guard let path = environment[variable], !path.isEmpty else {
                throw LocalClaudeError.missingVariable(variable)
            }
            let folder = LocalClaudeFolder(root: URL(filePath: path, directoryHint: .isDirectory))
            try requireFolder(folder.root, name: variable)
            return folder
        }

        /// The `.termrec` files of `folder` (`raw` or `scrubbed`), sorted by name; at least one.
        static func recordings(in folder: URL, name: String) throws -> [URL] {
            try requireFolder(folder, name: name)
            let files: [URL]
            do {
                files = try FileManager.default.contentsOfDirectory(at: folder, includingPropertiesForKeys: nil)
            } catch {
                throw LocalClaudeError.notAFolder(name)
            }
            let recordings = files.filter { $0.pathExtension == recordingExtension }
                .sorted { $0.lastPathComponent < $1.lastPathComponent }
            guard !recordings.isEmpty else {
                throw LocalClaudeError.noRecordings(name)
            }
            return recordings
        }

        private static func requireFolder(_ url: URL, name: String) throws {
            var isDirectory: ObjCBool = false
            guard FileManager.default.fileExists(atPath: url.path(percentEncoded: false), isDirectory: &isDirectory),
                  isDirectory.boolValue
            else {
                throw LocalClaudeError.notAFolder(name)
            }
        }
    }
#endif
