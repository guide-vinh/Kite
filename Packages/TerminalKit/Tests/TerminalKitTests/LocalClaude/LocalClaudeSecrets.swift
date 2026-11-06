#if KITE_LOCAL_RECORDINGS
    import Darwin
    import Foundation

    /// The secrets a local Claude recording is scrubbed of (brief T16 B1/B4): the account short name, the full name and
    /// each of its words, the host name (full and short, from `gethostname`, no network lookup), the home folder path,
    /// and the lines of the optional `extra-secrets.txt` in the recordings folder. Never printed.
    enum LocalClaudeSecrets {
        static func collect(folder: LocalClaudeFolder) throws -> [String] {
            let fullName = NSFullUserName()
            var secrets = [NSUserName(), fullName, NSHomeDirectory()]
            secrets += fullName.split(separator: " ").map(String.init)
            secrets += [hostName(), RecordingSecrets.shortHostName()].compactMap(\.self)
            let extra = folder.root.appending(path: ExtraSecretsFile.fileName)
            if FileManager.default.fileExists(atPath: extra.path(percentEncoded: false)) {
                secrets += try ExtraSecretsFile.secrets(fromText: LocalClaudeFiles.read(extra))
            }
            return secrets
        }

        private static func hostName() -> String? {
            var buffer = [CChar](repeating: 0, count: Int(MAXHOSTNAMELEN) + 1)
            guard gethostname(&buffer, buffer.count - 1) == 0 else {
                return nil
            }
            return String(decoding: buffer.prefix { $0 != 0 }.map { UInt8(bitPattern: $0) }, as: UTF8.self)
        }
    }
#endif
