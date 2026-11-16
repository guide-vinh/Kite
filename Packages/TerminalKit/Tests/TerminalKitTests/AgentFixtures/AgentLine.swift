/// One line of an agent fixture (step 50 X1b): styled spans, each an SGR prefix and its text. `bytes` is what the
/// program writes (each span's SGR, its text, a reset after a styled span); `text` is what the screen must show.
struct AgentLine: Sendable, Equatable {
    struct Span: Sendable, Equatable {
        let sgr: String
        let text: String

        static func styled(_ sgr: String, _ text: String) -> Span {
            Span(sgr: sgr, text: text)
        }

        static func plain(_ text: String) -> Span {
            Span(sgr: "", text: text)
        }
    }

    let spans: [Span]

    init(_ spans: [Span]) {
        self.spans = spans
    }

    /// A line with no style.
    init(plain text: String) {
        spans = [Span(sgr: "", text: text)]
    }

    var text: String {
        spans.map(\.text).joined()
    }

    var bytes: String {
        spans.map { span in
            span.sgr.isEmpty ? span.text : span.sgr + span.text + AgentSequences.resetStyle
        }.joined()
    }

    /// The column where the first span whose text is `text` starts (counting `Character`s, so only for lines whose
    /// characters are one cell wide each), or nil.
    func column(ofSpan text: String) -> Int? {
        var column = 0
        for span in spans {
            if span.text == text {
                return column
            }
            column += span.text.count
        }
        return nil
    }

    static func styled(_ sgr: String, _ text: String) -> Span {
        .styled(sgr, text)
    }

    static func plain(_ text: String) -> Span {
        .plain(text)
    }

    /// A rounded box `width` cells wide around `content` lines, each padded to the inner width (one-cell characters
    /// only), as Ink's `borderStyle="round"` draws it.
    static func roundBox(width: Int, content: [[Span]], border: String = "") -> [AgentLine] {
        let inner = width - 2
        let edge = String(repeating: "\u{2500}", count: inner)
        var lines = [AgentLine([styled(border, "\u{256D}" + edge + "\u{256E}")])]
        for spans in content {
            let used = spans.map(\.text.count).reduce(0, +) + 1
            let padding = String(repeating: " ", count: max(0, inner - used))
            lines.append(AgentLine(
                [styled(border, "\u{2502}"), plain(" ")] + spans + [plain(padding), styled(border, "\u{2502}")]
            ))
        }
        lines.append(AgentLine([styled(border, "\u{2570}" + edge + "\u{256F}")]))
        return lines
    }
}
