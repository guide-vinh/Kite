#if KITE_TERMINAL_RECORDER
    import Darwin

    /// Why the recorder makes no recording or stopped one. Compiled only into the recorder build; logged (never shown
    /// in the UI, the recorder is a developer tool), so no case carries a path, a byte or an environment value.
    enum TerminalRecorderError: Error, Equatable, Sendable, CustomStringConvertible {
        /// `KITE_TERMREC_DIR` is unset or empty.
        case directoryUnset
        /// The folder does not exist or is not a directory (also a symbolic link to one).
        case notADirectory
        /// The folder belongs to another user.
        case notOwnedByUser
        /// A system call failed with `errno`.
        case callFailed(call: String, code: Int32)

        var description: String {
            switch self {
            case .directoryUnset:
                "the recordings folder variable is unset or empty"
            case .notADirectory:
                "the recordings folder is not an existing directory"
            case .notOwnedByUser:
                "the recordings folder is not owned by the current user"
            case let .callFailed(call, code):
                "\(call) failed with errno \(code)"
            }
        }
    }
#endif
