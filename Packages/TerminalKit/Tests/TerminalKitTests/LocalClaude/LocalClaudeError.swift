#if KITE_LOCAL_RECORDINGS
    /// Why a local Claude recordings target failed (brief T16 B4). Messages name folders and file names only, never
    /// recorded content or environment values.
    enum LocalClaudeError: Error, Equatable, CustomStringConvertible {
        /// `KITE_CLAUDE_RECORDINGS` is not set or empty.
        case missingVariable(String)
        /// The recordings folder or one of its subfolders does not exist or is not a folder.
        case notAFolder(String)
        /// The folder holds no `.termrec` file.
        case noRecordings(String)
        case unreadable(file: String)
        case undecodable(file: String, TermRecordingError)
        /// Scrubbing or verifying a raw recording failed; nothing was written for it.
        case scrubFailed(file: String, LiveScrubError)
        /// A file in the scrubbed folder fails verification: it is not (or no longer) scrubbed.
        case unscrubbedInput(file: String, LiveScrubError)
        case writeFailed(file: String, call: String, errno: Int32)

        var description: String {
            switch self {
            case let .missingVariable(name):
                "\(name) is not set: run this through `make scrub-claude` or `make replay-claude`"
            case let .notAFolder(name):
                "\(name) is not a folder"
            case let .noRecordings(name):
                "no .termrec file in \(name): see docs/slp/T16-recording-procedure.md"
            case let .unreadable(file):
                "\(file): cannot be read"
            case let .undecodable(file, error):
                "\(file): not a valid .termrec file (\(error))"
            case let .scrubFailed(file, error):
                "\(file): scrub refused, nothing written (\(error))"
            case let .unscrubbedInput(file, error):
                "\(file): refused, not a scrubbed recording (\(error))"
            case let .writeFailed(file, call, code):
                "\(file): \(call) failed with errno \(code)"
            }
        }
    }
#endif
