/// One step of a session script. The recorder runs the steps in order against the program's PTY master.
enum SessionScriptStep: Sendable, Equatable {
    /// Waits (at most the recorder's step timeout, `RecordingTiming.stepTimeout` by default) until `text` appears in
    /// the output after the previous match.
    case waitForOutput(String)
    /// Waits a fixed time while reading output.
    case pause(Duration)
    /// Writes the UTF-8 bytes of the text, as typed.
    case type(String)
    /// Writes raw bytes (ESC, control keys, function keys).
    case send([UInt8])
    /// Applies a new window size and records an `r` event.
    case resize(rows: UInt16, columns: UInt16)

    /// `.resize` to `size`.
    static func resize(to size: TermRecordingSize) -> SessionScriptStep {
        .resize(rows: size.rows, columns: size.columns)
    }
}
