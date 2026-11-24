import Foundation

/// The seeded transcript rows of the parity stream (brief KE-B), in the style of `ClaudeStyleFixture`: `⏺` answers
/// and tool calls, `⎿` results, Vietnamese (NFC, some NFD), CJK, OSC 8 links, diff rows with 256-colour backgrounds
/// and code rows with truecolor tokens. Hand-written vocabulary, invented names; nothing from a real session.
struct ParityTranscript {
    /// Widest row, so no row wraps at 120 columns.
    static let maxColumns = 112
    private static let rowKinds: UInt64 = 10
    private static let nfdOdds: UInt64 = 4
    private static let paletteSize: UInt64 = 256
    private static let words = [
        "the", "parser", "reads", "each", "token", "and", "returns", "a", "node", "for", "Sources/Lantern/Parser.swift",
        "func", "let", "value", "tests", "pass", "now", "fixed", "build", "error", "line", "42", "TerminalGrid",
        "scroll", "region", "render", "frame", "cache", "update", "check", "struct", "return", "nil", "guard",
    ]
    private static let tools = ["Read", "Update", "Bash", "Grep", "Write", "Search"]
    private static let vietnamese = [
        "Đã sửa lỗi trong bộ phân tích cú pháp", "Kiểm tra lại các tệp nguồn", "Tiếng Việt có dấu: ằ ẫ ộ ữ Ự Ệ",
        "Chạy thử nghiệm và xem kết quả", "Cập nhật tài liệu hướng dẫn",
    ]
    private static let cjk = ["中文字符測試", "日本語のテキスト", "한국어 문장", "解析器已更新"]
    private static let underline = "\u{1B}[4m"
    private static let removedBackground = "\u{1B}[48;5;52m"
    private static let addedBackground = "\u{1B}[48;5;22m"

    private var random: RenderSplitMix64

    init(seed: UInt64) {
        random = RenderSplitMix64(seed: seed)
    }

    mutating func next(_ bound: UInt64) -> UInt64 {
        random.next() % bound
    }

    mutating func pick<Element>(_ items: [Element]) -> Element {
        items[Int(next(UInt64(items.count)))]
    }

    /// The next transcript row.
    mutating func row() -> ParityLine {
        switch next(Self.rowKinds) {
        case 0, 1: answer()
        case 2: toolCall()
        case 3: result()
        case 4: vietnameseRow()
        case 5: cjkRow()
        case 6: linkRow()
        case 7: diffRow()
        case 8: codeRow()
        default: .blank
        }
    }

    /// Words up to `budget` columns.
    private mutating func words(_ budget: Int) -> String {
        var text = ""
        while true {
            let word = pick(Self.words)
            let added = text.isEmpty ? word : " " + word
            guard text.count + added.count <= budget else {
                return text
            }
            text += added
        }
    }

    private mutating func answer() -> ParityLine {
        var line = ParityLine()
        line.styled(ClaudeStyleFixture.bulletColor, ClaudeStyleFixture.bullet)
        line.text(" " + words(Int(next(UInt64(Self.maxColumns - 10))) + 8))
        return line
    }

    private mutating func toolCall() -> ParityLine {
        var line = ParityLine()
        line.styled(ClaudeStyleFixture.bulletColor, ClaudeStyleFixture.bullet)
        line.styled(AgentSequences.bold, " " + pick(Self.tools))
        line.text("(Sources/Lantern/File\(next(1000)).swift)")
        return line
    }

    private mutating func result() -> ParityLine {
        var line = ParityLine()
        line.text("  \(ClaudeStyleFixture.result)  ")
        line.styled(AgentSequences.dim, words(Int(next(60)) + 10))
        return line
    }

    private mutating func vietnameseRow() -> ParityLine {
        let phrase = pick(Self.vietnamese)
        let text = next(Self.nfdOdds) == 0
            ? phrase.decomposedStringWithCanonicalMapping : phrase.precomposedStringWithCanonicalMapping
        var line = ParityLine()
        line.text("  ")
        line.text(text, columns: phrase.count)
        return line
    }

    private mutating func cjkRow() -> ParityLine {
        var line = ParityLine()
        line.styled(ClaudeStyleFixture.bulletColor, ClaudeStyleFixture.bullet)
        line.text(" ")
        for _ in 0 ... next(3) {
            let phrase = pick(Self.cjk)
            let columns = phrase.unicodeScalars.reduce(0) { $0 + ($1 == " " ? 1 : 2) }
            line.text(phrase + " ", columns: columns + 1)
        }
        return line
    }

    private mutating func linkRow() -> ParityLine {
        var line = ParityLine()
        let path = "Sources/Lantern/File\(next(1000)).swift"
        line.text("  See ")
        line.segments.append(.link("file:///work/lantern/" + path))
        line.styled(Self.underline, path)
        line.segments.append(.link(nil))
        line.text(" for " + words(30))
        return line
    }

    private mutating func diffRow() -> ParityLine {
        var line = ParityLine()
        let added = next(2) == 0
        line.text("    \(next(500)) ")
        line.styled(added ? Self.addedBackground : Self.removedBackground, (added ? "+ " : "- ") + words(70))
        return line
    }

    private mutating func codeRow() -> ParityLine {
        var line = ParityLine()
        line.text("    ")
        for _ in 0 ... next(6) {
            let colour = AgentSequences.truecolor(
                red: Int(next(Self.paletteSize)), green: Int(next(Self.paletteSize)), blue: Int(next(Self.paletteSize))
            )
            line.styled(colour, pick(Self.words))
            line.text(" ")
        }
        return line
    }
}
