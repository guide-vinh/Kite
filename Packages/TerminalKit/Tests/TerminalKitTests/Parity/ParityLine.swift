/// One row of the parity stream (brief KE-B): SGR, text and OSC 8 segments, and the columns its text takes.
struct ParityLine: Sendable, Equatable {
    enum Segment: Sendable, Equatable {
        /// An SGR sequence.
        case style(String)
        /// Printable text.
        case text(String)
        /// An OSC 8 open (`uri`) or close (nil).
        case link(String?)
    }

    var segments: [Segment] = []
    /// Cells the text takes (CJK two each).
    var columns = 0

    static let blank = ParityLine()

    mutating func style(_ sgr: String) {
        segments.append(.style(sgr))
    }

    mutating func text(_ text: String, columns: Int) {
        segments.append(.text(text))
        self.columns += columns
    }

    /// One-cell characters only.
    mutating func text(_ text: String) {
        self.text(text, columns: text.count)
    }

    /// `text` in `sgr`, then a reset.
    mutating func styled(_ sgr: String, _ text: String, columns: Int? = nil) {
        style(sgr)
        self.text(text, columns: columns ?? text.count)
        style(AgentSequences.resetStyle)
    }

    /// The spans of an `AgentLine` (one-cell characters), as `AgentLine.bytes` writes them.
    init(_ line: AgentLine) {
        for span in line.spans {
            if span.sgr.isEmpty {
                text(span.text)
            } else {
                styled(span.sgr, span.text)
            }
        }
    }

    init() {}
}
