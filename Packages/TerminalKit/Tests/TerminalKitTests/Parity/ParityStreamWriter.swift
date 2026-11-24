/// Builds the frames of the parity stream (brief KE-B) and counts every byte by its kind.
struct ParityStreamWriter {
    private static let asciiLimit: UInt8 = 0x80
    private(set) var frames: [[UInt8]] = []
    private(set) var counts: [ParityByteKind: Int] = [:]
    private(set) var byteCount = 0
    private var frame: [UInt8] = []

    mutating func append(_ kind: ParityByteKind, _ text: String) {
        let bytes = Array(text.utf8)
        frame += bytes
        counts[kind, default: 0] += bytes.count
    }

    /// Text: ASCII and non-ASCII bytes counted apart.
    mutating func text(_ text: String) {
        let bytes = Array(text.utf8)
        let ascii = bytes.reduce(0) { $0 + ($1 < Self.asciiLimit ? 1 : 0) }
        frame += bytes
        counts[.asciiText, default: 0] += ascii
        counts[.otherText, default: 0] += bytes.count - ascii
    }

    mutating func write(_ line: ParityLine) {
        for segment in line.segments {
            switch segment {
            case let .style(sgr): append(.sgr, sgr)
            case let .text(text): self.text(text)
            case let .link(uri):
                append(.hyperlink, AgentSequences.osc + "8;;" + (uri ?? "") + AgentSequences.stringTerminator)
            }
        }
    }

    mutating func newline() {
        append(.lineBreak, AgentSequences.newline)
    }

    /// Ends the frame being written.
    mutating func endFrame() {
        byteCount += frame.count
        frames.append(frame)
        frame = []
    }
}
