import Foundation

/// The four generated output streams of the soak (G10), endless and seeded (nothing checked in, nothing read from a
/// real terminal). `next()` returns one chunk as a PTY read would deliver it and the pause before the next one.
///
/// - `agent`: an agent CLI's turn: a spinner status line redrawn in DEC 2026 brackets at 10 Hz for a few seconds,
///   then an answer of styled lines (bullets, code, OSC 8 links, Vietnamese, CJK, emoji) in quick chunks, a tool box,
///   and an OSC 9 notification.
/// - `log`: a fast log, `logLinesPerChunk` coloured lines every `logPause` (2,000 lines a second).
/// - `tui`: a full-screen program on the alternate screen, every row redrawn at 20 Hz in DEC 2026 brackets.
/// - `longLines`: one JSON-like line of 2 to 32 KiB every `longLinePause`, soft-wrapped by the grid.
struct SoakFixture {
    enum Kind: String, CaseIterable, Sendable {
        case agent
        case log
        case tui
        case longLines = "long-lines"
    }

    struct Chunk {
        var bytes: [UInt8]
        var pause: Duration
    }

    static let seed: UInt64 = 0x50A4_6010
    static let spinnerPause: Duration = .milliseconds(100)
    static let spinnerFrames: UInt64 = 30
    static let answerPause: Duration = .milliseconds(50)
    static let answerChunks = 8
    static let answerLinesPerChunk: UInt64 = 6
    static let logPause: Duration = .milliseconds(10)
    static let logLinesPerChunk = 20
    static let tuiPause: Duration = .milliseconds(50)
    static let longLinePause: Duration = .milliseconds(200)
    static let minLongLineBytes: UInt64 = 2 * 1024
    static let maxLongLineBytes: UInt64 = 32 * 1024
    private static let spinner = ["·", "✢", "✳", "✶", "✻", "✽"]
    private static let words = [
        "build", "engine", "scrollback", "render", "thread", "swift", "actor", "session", "review", "commit",
        "Tiếng", "Việt", "có", "dấu", "中文", "測試", "日本語", "한국어", "✨", "🚀", "👍🏽",
    ]
    private static let levels = [("32", "INFO "), ("33", "WARN "), ("31", "ERROR"), ("36", "DEBUG")]

    let kind: Kind
    private var random: RenderSplitMix64
    private var step: UInt64 = 0
    private var queue: [Chunk] = []

    init(_ kind: Kind) {
        self.kind = kind
        random = RenderSplitMix64(seed: Self.seed &+ UInt64(Kind.allCases.firstIndex(of: kind) ?? 0))
    }

    mutating func next() -> Chunk {
        step &+= 1
        switch kind {
        case .agent: return nextAgent()
        case .log: return Chunk(bytes: logChunk(), pause: Self.logPause)
        case .tui: return Chunk(bytes: tuiFrame(), pause: Self.tuiPause)
        case .longLines: return Chunk(bytes: longLine(), pause: Self.longLinePause)
        }
    }

    // MARK: Agent

    private mutating func nextAgent() -> Chunk {
        if queue.isEmpty {
            queue = agentTurn()
        }
        return queue.removeFirst()
    }

    private mutating func agentTurn() -> [Chunk] {
        var chunks = (0 ..< Self.spinnerFrames).map { frame in
            Chunk(bytes: spinnerFrame(frame), pause: Self.spinnerPause)
        }
        for _ in 0 ..< Self.answerChunks {
            var bytes = Array("\r\u{1B}[2K".utf8)
            for _ in 0 ..< Self.answerLinesPerChunk {
                bytes += answerLine() + Array("\r\n".utf8)
            }
            chunks.append(Chunk(bytes: bytes, pause: Self.answerPause))
        }
        chunks.append(Chunk(bytes: toolBox() + Array("\u{1B}]9;Done\u{07}".utf8), pause: Self.spinnerPause))
        return chunks
    }

    private func spinnerFrame(_ frame: UInt64) -> [UInt8] {
        let glyph = Self.spinner[Int(frame) % Self.spinner.count]
        let text = "\u{1B}[?2026h\r\u{1B}[2K\u{1B}[38;5;174m\(glyph)\u{1B}[0m Thinking… (\(frame / 10)s · ↑ "
            + "\(step % 10000) tokens · \u{1B}[2mesc to interrupt\u{1B}[0m)\u{1B}[?2026l"
        return Array(text.utf8)
    }

    private mutating func answerLine() -> [UInt8] {
        switch random.next() % 4 {
        case 0: return Array("\u{1B}[1m⏺\u{1B}[0m ".utf8) + sentence(12)
        case 1: return Array("  \u{1B}[38;2;180;210;255m".utf8) + sentence(8) + Array("\u{1B}[0m".utf8)
        case 2:
            let id = random.next() % 1000
            let link = "\u{1B}]8;id=s\(id);file:///soak/\(id).swift\u{1B}\\Soak\(id).swift\u{1B}]8;;\u{1B}\\"
            return Array("  See \(link) ".utf8) + sentence(6)
        default: return Array("  - ".utf8) + sentence(10)
        }
    }

    private mutating func sentence(_ count: UInt64) -> [UInt8] {
        let length = Int(count + random.next() % count)
        return Array((0 ..< length).map { _ in Self.words[Int(random.next() % UInt64(Self.words.count))] }
            .joined(separator: " ").utf8)
    }

    private func toolBox() -> [UInt8] {
        let width = 60
        let rule = String(repeating: "─", count: width)
        let middle = "│ Bash(swift test --filter Soak\(step % 100))"
            .padding(toLength: width + 1, withPad: " ", startingAt: 0)
        return Array("\u{1B}[38;5;244m╭\(rule)╮\r\n\(middle)│\r\n╰\(rule)╯\u{1B}[0m\r\n".utf8)
    }

    // MARK: Log

    private mutating func logChunk() -> [UInt8] {
        var bytes: [UInt8] = []
        for line in 0 ..< Self.logLinesPerChunk {
            let count = step &* UInt64(Self.logLinesPerChunk) &+ UInt64(line)
            let (colour, level) = Self.levels[Int(random.next() % UInt64(Self.levels.count))]
            let millis = random.next() % 900
            let text = "\u{1B}[2m22:\(count / 60000 % 60):\(count / 1000 % 60).\(count % 1000)\u{1B}[0m "
                + "\u{1B}[\(colour)m\(level)\u{1B}[0m [worker-\(random.next() % 16)] GET /api/items/\(count % 100_000) "
                + "200 \(millis)ms req=\(String(random.next(), radix: 16))\r\n"
            bytes += Array(text.utf8)
        }
        return bytes
    }

    // MARK: TUI

    private mutating func tuiFrame() -> [UInt8] {
        var text = step == 1 ? "\u{1B}[?1049h\u{1B}[?25l" : ""
        text += "\u{1B}[?2026h\u{1B}[H\u{1B}[7m"
            + " soak-top · \(step) frames".padding(toLength: SoakConfiguration.columns, withPad: " ", startingAt: 0)
            + "\u{1B}[0m"
        for row in 2 ... SoakConfiguration.rows {
            let load = Int(random.next() % 40)
            let bar = String(repeating: "█", count: load) + "▌"
            let colour = 31 + Int(random.next() % 6)
            text += "\u{1B}[\(row);1H\(String(format: "%5d", row * 97)) soak  \u{1B}[\(colour)m"
                + bar.padding(toLength: 42, withPad: " ", startingAt: 0)
                + "\u{1B}[0m \(random.next() % 100).\(random.next() % 10)% 中文 proc-\(row)\u{1B}[K"
        }
        text += "\u{1B}[?2026l"
        return Array(text.utf8)
    }

    // MARK: Long lines

    private mutating func longLine() -> [UInt8] {
        let target = Int(Self.minLongLineBytes + random.next() % (Self.maxLongLineBytes - Self.minLongLineBytes))
        var bytes = Array("{\"batch\":\(step),\"items\":[".utf8)
        while bytes.count < target {
            let id = random.next() % 1_000_000
            let note = random.next() % 8 == 0 ? "中文 Tiếng Việt" : "plain"
            bytes += Array("{\"id\":\(id),\"name\":\"item-\(id)\",\"note\":\"\(note)\",\"ok\":true},".utf8)
        }
        return bytes + Array("{}]}\r\n".utf8)
    }
}
