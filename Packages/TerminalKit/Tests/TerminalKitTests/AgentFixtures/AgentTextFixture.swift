import Foundation
import Testing

/// Text an agent prints (step 50 X1b, A5), with the width in cells a program built on Ink assumes for it
/// (`string-width`: East Asian Wide and Fullwidth = 2, combining marks and ZWJ = 0, an emoji presentation sequence
/// or ZWJ sequence = 2, ambiguous = 1). Codex's `unicode-width` gives the same numbers for these samples. Written
/// from public knowledge of those libraries; invented file names only.
struct AgentTextSample: Sendable, CustomTestStringConvertible {
    let name: String
    let text: String
    /// The cells the agent assumes the text takes.
    let agentWidth: Int

    var testDescription: String {
        name
    }
}

enum AgentTextFixture {
    static let vietnamese = "Ti\u{1EBF}ng Vi\u{1EC7}t"
    static let fileName = "B\u{00E1}o c\u{00E1}o tu\u{1EA7}n.md"

    /// The agent glyphs, one cell each in Ink.
    static let agentGlyphs: [String] = [
        "\u{23FA}", "\u{23BF}", "\u{273B}", "\u{2733}", "\u{2736}", "\u{2722}", "\u{273D}", "\u{00B7}", "\u{25CF}",
        "\u{2590}", "\u{259B}", "\u{259C}", "\u{258C}", "\u{259D}", "\u{2598}", "\u{256D}", "\u{256E}", "\u{2570}",
        "\u{256F}", "\u{2502}", "\u{2500}", "\u{2022}", "\u{2514}", "\u{203A}",
    ]

    static let samples: [AgentTextSample] = [
        AgentTextSample(name: "vietnamese-nfc", text: vietnamese, agentWidth: 10),
        AgentTextSample(name: "vietnamese-nfd", text: vietnamese.decomposedStringWithCanonicalMapping, agentWidth: 10),
        AgentTextSample(name: "file-name-nfd", text: fileName.decomposedStringWithCanonicalMapping, agentWidth: 15),
        AgentTextSample(name: "vs16-ballot-box", text: "\u{2611}\u{FE0F} done", agentWidth: 7),
        AgentTextSample(name: "vs16-warning", text: "\u{26A0}\u{FE0F} warn", agentWidth: 7),
        AgentTextSample(name: "zwj-technologist", text: "\u{1F469}\u{200D}\u{1F4BB} dev", agentWidth: 6),
        AgentTextSample(
            name: "cjk",
            text: "\u{65E5}\u{672C}\u{8A9E}\u{306E}\u{30C6}\u{30B9}\u{30C8} \u{4E2D}\u{6587}",
            agentWidth: 19
        ),
        AgentTextSample(name: "agent-glyphs", text: agentGlyphs.joined(), agentWidth: agentGlyphs.count),
    ]
}
