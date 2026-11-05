/// Size limits of the session recorder and the `.termrec` scrubber.
enum RecordingLimits {
    /// The recorder fails when a session produces more output than this.
    static let maximumRecordingBytes = 1 << 20
    /// Secrets shorter than this many UTF-8 bytes are ignored: they would scrub ordinary text.
    static let minimumSecretLength = 3
    /// Bytes requested per `read` from the PTY master.
    static let readChunkSize = 4096
    /// The terminal size a script starts with unless it says otherwise.
    static let defaultSize = TermRecordingSize(rows: 24, columns: 80)
    /// The size the scripts resize to.
    static let resizedSize = TermRecordingSize(rows: 30, columns: 100)
}
