import Foundation

/// Snapshot-only sample: a Claude-Code-like session as ANSI text (the Kite Sky renders' terminal), plus one row of the
/// 16 ANSI colours and a dim line. Fed into real Kite terminal views by `SampleTerminalOutput.feedSample(_:)`.
enum ClaudeCodeSampleOutput {
    private static let esc = "\u{1B}["
    /// Width of the boxed welcome banner (inner columns).
    private static let boxWidth = 38
    /// Width of the dim rule above the prompt.
    private static let ruleWidth = 96

    private static func sgr(_ code: String, _ text: String) -> String {
        "\(esc)\(code)m\(text)\(esc)0m"
    }

    private static func padded(_ text: String) -> String {
        text + String(repeating: " ", count: max(boxWidth - text.count, 0))
    }

    private static var welcomeBox: [String] {
        let rule = String(repeating: "─", count: boxWidth)
        return [
            sgr("2", "╭\(rule)╮"),
            sgr("2", "│") + " " + sgr("33", "✻") + sgr("1", " Welcome to Claude Code")
                + String(repeating: " ", count: boxWidth - " ✻ Welcome to Claude Code".count) + sgr("2", "│"),
            sgr("2", "│") + sgr("2", padded("   cwd: ~/Developer/Kite")) + sgr("2", "│"),
            sgr("2", "╰\(rule)╯"),
        ]
    }

    private static var session: [String] {
        let bullet = sgr("32", "⏺")
        return [
            sgr("34", "~/Developer/Kite") + " " + sgr("35", "main") + " " + sgr("33", "↑2") + " " + sgr("36", "❯")
                + " claude",
        ] + welcomeBox + [
            sgr("2", ">") + " Fix the failing GitKit parser test",
            bullet + " " + sgr("1", "Read") + "(Packages/GitKit/Sources/StatusParser.swift)",
            "  " + sgr("2", "⎿  Read 214 lines"),
            bullet + " " + sgr("1", "Update") + "(StatusParser.swift)",
            "  " + sgr("2", "⎿  Updated with ") + sgr("32", "3 additions") + sgr("2", " and ") + sgr("31", "1 removal"),
            bullet + " " + sgr("1", "Bash") + "(swift test --package-path Packages/GitKit)",
            "  " + sgr("2", "⎿  ") + sgr("32", "✔ Test run with 42 tests passed after 0.31 seconds."),
            sgr("33", "✻") + " Done. The rename entry now keeps its original path.",
        ]
    }

    private static var colours: [String] {
        let normal = (0 ..< 8).map { sgr("\(30 + $0)", "■\($0)") }.joined(separator: " ")
        let bright = (0 ..< 8).map { sgr("\(90 + $0)", "■\($0 + 8)") }.joined(separator: " ")
        return [normal + "  " + bright, sgr("2", "dim (SGR 2): ? for shortcuts")]
    }

    private static var footer: [String] {
        [sgr("2", String(repeating: "─", count: ruleWidth)), "> "]
    }

    /// The design's session only (fits the 344 pt default panel): prompt, welcome box, tool lines, rule, `>` prompt.
    static var sessionText: String {
        (session + footer).joined(separator: "\r\n")
    }

    /// The whole sample: the session, then one row of the 16 ANSI colours and a dim line, the rule and the prompt.
    static var text: String {
        (session + colours + footer).joined(separator: "\r\n")
    }
}
