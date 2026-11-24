import SwiftTerm
import TerminalCore
import Testing

/// Emoji and mark clusters fed as the same bytes to TerminalCore and to SwiftTerm's headless `Terminal` (brief KE-C
/// item 1). Each engine reports the cursor column and the content of each cell (a wide tail skipped); the table is
/// printed for the report. The Kite engine must follow the target rule: each grapheme below is 2 columns in one cell
/// (1 for a decomposed letter), as Ink's string-width counts them.
struct EmojiClusterParityTests {
    struct Sample: CustomTestStringConvertible, Sendable {
        let name: String
        let text: String
        /// Kite's cursor column after the text, from column 0.
        let columns: Int
        /// Kite's cell contents.
        let cells: [String]

        var testDescription: String {
            name
        }
    }

    private static let width = 80
    private static let height = 4

    static let samples: [Sample] = [
        Sample(name: "modifier 👍🏽", text: "\u{1F44D}\u{1F3FD}", columns: 2, cells: ["\u{1F44D}\u{1F3FD}"]),
        Sample(name: "narrow base ☝🏽", text: "\u{261D}\u{1F3FD}", columns: 2, cells: ["\u{261D}\u{1F3FD}"]),
        Sample(name: "modifier after a letter", text: "a\u{1F3FD}", columns: 3, cells: ["a", "\u{1F3FD}"]),
        Sample(name: "flag 🇻🇳", text: "\u{1F1FB}\u{1F1F3}", columns: 2, cells: ["\u{1F1FB}\u{1F1F3}"]),
        Sample(
            name: "two flags 🇻🇳🇯🇵", text: "\u{1F1FB}\u{1F1F3}\u{1F1EF}\u{1F1F5}", columns: 4,
            cells: ["\u{1F1FB}\u{1F1F3}", "\u{1F1EF}\u{1F1F5}"]
        ),
        Sample(name: "lone RI", text: "\u{1F1FB}", columns: 2, cells: ["\u{1F1FB}"]),
        Sample(
            name: "flag + lone RI", text: "\u{1F1FB}\u{1F1F3}\u{1F1EF}", columns: 4,
            cells: ["\u{1F1FB}\u{1F1F3}", "\u{1F1EF}"]
        ),
        Sample(
            name: "ZWJ 👨‍👩‍👧", text: "\u{1F468}\u{200D}\u{1F469}\u{200D}\u{1F467}", columns: 2,
            cells: ["\u{1F468}\u{200D}\u{1F469}\u{200D}\u{1F467}"]
        ),
        Sample(
            name: "ZWJ with modifiers 👩🏽‍💻", text: "\u{1F469}\u{1F3FD}\u{200D}\u{1F4BB}", columns: 2,
            cells: ["\u{1F469}\u{1F3FD}\u{200D}\u{1F4BB}"]
        ),
        Sample(name: "VS16 ❤️", text: "\u{2764}\u{FE0F}", columns: 2, cells: ["\u{2764}\u{FE0F}"]),
        Sample(name: "keycap 1️⃣", text: "1\u{FE0F}\u{20E3}", columns: 2, cells: ["1\u{FE0F}\u{20E3}"]),
        Sample(name: "é decomposed", text: "e\u{301}", columns: 1, cells: ["e\u{301}"]),
        Sample(
            name: "Vietnamese stacked Tiếng", text: "Tie\u{302}\u{301}ng", columns: 5,
            cells: ["T", "i", "e\u{302}\u{301}", "n", "g"]
        ),
    ]

    struct Result: Equatable, CustomStringConvertible {
        var column: Int
        var cells: [String]

        var description: String {
            "col \(column), cells " + cells.map { "[" + Self.hex($0) + "]" }.joined()
        }

        private static func hex(_ text: String) -> String {
            text.unicodeScalars.map { String($0.value, radix: 16) }.joined(separator: " ")
        }
    }

    static func kite(_ text: String) -> Result {
        var emulator = TerminalEmulator(columns: width, rows: height)
        emulator.feed(Array(text.utf8))
        let row = emulator.screen.row(at: 0)
        let cells = row.cells.filter { $0.width != .wideTail }
            .map { String(String.UnicodeScalarView(row.characters(of: $0))) }
        return Result(column: emulator.screen.cursor.column, cells: Array(cells.prefix { $0 != " " }))
    }

    static func swiftTerm(_ text: String) -> Result {
        let delegate = ReplaySwiftTermDelegate()
        let terminal = SwiftTerm.Terminal(
            delegate: delegate, options: SwiftTerm.TerminalOptions(cols: width, rows: height)
        )
        terminal.feed(byteArray: Array(text.utf8))
        var cells: [String] = []
        if let line = terminal.getLine(row: 0) {
            for column in 0 ..< min(width, line.count) {
                let cell = line[column]
                if column > 0, cell.width == 0, line[column - 1].width == 2 {
                    continue
                }
                let character = terminal.getCharacter(for: cell)
                guard character != "\u{0}", character != " " else {
                    break
                }
                cells.append(String(character))
            }
        }
        return Result(column: terminal.getCursorLocation().x, cells: cells)
    }

    @Test(arguments: samples)
    func kiteCountsEachGraphemeAsStringWidthDoes(sample: Sample) {
        let kite = Self.kite(sample.text)
        let swiftTerm = Self.swiftTerm(sample.text)
        // The comparison table for the report (brief KE-C item 1).
        print("KE-C cluster | \(sample.name) | kite \(kite) | swiftTerm \(swiftTerm)")
        #expect(kite == Result(column: sample.columns, cells: sample.cells))
    }
}
