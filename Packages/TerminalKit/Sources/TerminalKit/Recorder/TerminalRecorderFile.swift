#if KITE_TERMINAL_RECORDER
    import Darwin
    import Foundation

    /// One open recording file. Compiled only into the recorder build.
    ///
    /// Created with `O_EXCL | O_NOFOLLOW` (an existing file or a symbolic link at the name is refused, nothing outside
    /// the folder is written) and mode 0600 regardless of the umask (`fchmod`). Used only on the recorder's serial
    /// queue.
    struct TerminalRecorderFile: Sendable {
        private static let fileExtension = "termrec"
        private static let openFlags = O_WRONLY | O_CREAT | O_EXCL | O_CLOEXEC | O_NOFOLLOW

        let name: String
        private let descriptor: Int32

        /// `<UTC yyyyMMdd-HHmmss>-<pid>.termrec`.
        static func name(for date: Date, pid: pid_t) -> String {
            "\(TerminalRecorderClock.compactUTC(date))-\(pid).\(fileExtension)"
        }

        /// Creates `name` in `directory`; fails when anything already exists at that name.
        static func create(
            named name: String,
            in directory: URL
        ) throws(TerminalRecorderError) -> TerminalRecorderFile {
            let path = directory.appending(path: name, directoryHint: .notDirectory).path(percentEncoded: false)
            let descriptor = open(path, openFlags, TerminalRecorderLimits.fileMode)
            guard descriptor >= 0 else {
                throw .callFailed(call: "open", code: errno)
            }
            guard fchmod(descriptor, TerminalRecorderLimits.fileMode) == 0 else {
                let code = errno
                Darwin.close(descriptor)
                throw .callFailed(call: "fchmod", code: code)
            }
            return TerminalRecorderFile(name: name, descriptor: descriptor)
        }

        /// Writes all of `bytes`, retrying after `EINTR` and short writes.
        func append(_ bytes: [UInt8]) throws(TerminalRecorderError) {
            var offset = 0
            while offset < bytes.count {
                let written = bytes[offset...].withUnsafeBytes { Darwin.write(descriptor, $0.baseAddress, $0.count) }
                if written < 0 {
                    let code = errno
                    if code == EINTR {
                        continue
                    }
                    throw .callFailed(call: "write", code: code)
                }
                offset += written
            }
        }

        /// Closes the descriptor; returns the `errno` of a failed `close`, `nil` on success.
        func close() -> Int32? {
            Darwin.close(descriptor) == 0 ? nil : errno
        }
    }
#endif
