/// A long Claude-style transcript for the memory measurement (step 50 X1b, A12), generated line by line so the
/// input never sits in memory: a repeating pattern of a `⏺` tool call, `⎿` result lines, a diff with 256-colour
/// additions and strikethrough removals, and plain answer text, 60 to 110 cells wide. Invented content only.
enum ClaudeStyleTranscript {
    static let columns = 120
    static let rows = 40
    static let patternLength = 8
    private static let words = ["parser", "token", "stream", "buffer", "lantern", "render", "cache", "index"]

    static func line(_ index: Int) -> String {
        let word = words[index % words.count]
        let file = "Sources/Lantern/\(word.capitalized)\(index % 97).swift"
        let text = switch index % patternLength {
        case 0:
            AgentLine([.styled(ClaudeStyleFixture.bulletColor, ClaudeStyleFixture.bullet),
                       .styled(AgentSequences.bold, " Update"), .plain("(\(file))")])
        case 1:
            AgentLine([.plain("  \(ClaudeStyleFixture.result)  "),
                       .styled(AgentSequences.dim, "Updated \(file) with \(index % 13) additions and 1 removal")])
        case 2, 3:
            AgentLine([.styled(ClaudeStyleFixture.addedColor, "      \(index % 400) + let \(word) = make\(index)()"),
                       .plain("  // keeps the \(word) in step with the stream")])
        case 4:
            AgentLine([.styled(AgentSequences.strikethrough, "      \(index % 400) - let \(word) = old\(index)()")])
        default:
            AgentLine(plain: "  The \(word) now reads line \(index) once, so the \(words[(index + 3) % words.count]) "
                + "stays in step with what the user sees on screen.")
        }
        return text.bytes + AgentSequences.newline
    }

    /// Lines `range` as one chunk of output.
    static func chunk(_ range: Range<Int>) -> [UInt8] {
        Array(range.map(line).joined().utf8)
    }
}
