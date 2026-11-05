/// One step of a screen fuzz input: bytes for `TerminalEmulator.feed`, or a resize.
enum ScreenFuzzStep: Sendable, CustomStringConvertible {
    case bytes([UInt8])
    case resize(columns: Int, rows: Int)

    /// Bytes in the step (0 for a resize).
    var byteCount: Int {
        if case let .bytes(bytes) = self {
            return bytes.count
        }
        return 0
    }

    var description: String {
        switch self {
        case let .bytes(bytes): "bytes(\(bytes.count))"
        case let .resize(columns, rows): "resize(\(columns)x\(rows))"
        }
    }
}
