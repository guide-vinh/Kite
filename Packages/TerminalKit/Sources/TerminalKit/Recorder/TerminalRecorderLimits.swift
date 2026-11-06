#if KITE_TERMINAL_RECORDER
    import Darwin

    /// Limits and fixed values of the local terminal recorder (brief T16 A3). Compiled only into the recorder build.
    enum TerminalRecorderLimits {
        /// A recording stops (writes `end`, closes) before its file would grow past this many bytes, so a runaway
        /// session cannot fill the disk.
        static let maxRecordingBytes = 64 << 20
        /// Owner read/write only, whatever the umask.
        static let fileMode: mode_t = 0o600
        /// Nanoseconds per millisecond, for the event times.
        static let nanosecondsPerMillisecond: UInt64 = 1_000_000
    }
#endif
