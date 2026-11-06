#if KITE_TERMINAL_RECORDER
    import Foundation

    /// Where the recorder reads its folder from and how large a recording may grow. Compiled only into the recorder
    /// build.
    ///
    /// The app uses `live` (the process environment). Tests bind `override` for the duration of one
    /// `PseudoTerminal.start` (a task-local value, so no process environment is mutated and no global state is shared
    /// between tests).
    struct TerminalRecorderConfiguration: Sendable {
        /// The environment variable that names the recordings folder (set by `make run-termrec`).
        static let directoryVariable = "KITE_TERMREC_DIR"

        /// The configuration of the current task: the override when a test bound one, else `live`.
        @TaskLocal static var override: TerminalRecorderConfiguration?

        static var current: TerminalRecorderConfiguration {
            override ?? live
        }

        /// The app's own process environment and the default size cap.
        static var live: TerminalRecorderConfiguration {
            TerminalRecorderConfiguration(environment: ProcessInfo.processInfo.environment)
        }

        /// The environment `directoryVariable` is read from.
        var environment: [String: String]
        /// The size cap of one recording file.
        var maxRecordingBytes = TerminalRecorderLimits.maxRecordingBytes
        /// The user who must own the folder.
        var ownerID: uid_t = getuid()
        /// Test-only completion hook: called once, on the recorder's queue, with the file name after the recording
        /// file is closed (end of session, size cap or write error). `nil` in the app.
        var onFinished: (@Sendable (String) -> Void)?

        /// The value of `directoryVariable`, `nil` when unset.
        var directoryValue: String? {
            environment[Self.directoryVariable]
        }
    }
#endif
