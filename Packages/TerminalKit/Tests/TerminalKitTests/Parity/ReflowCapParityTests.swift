import SwiftTerm
import TerminalCore
import Testing

/// Reflow of a full scrollback 120 → 80 → 120 on both engines, the same bytes (brief KE-C item 2): physical lines
/// kept, logical lines kept, and the tag of the first and last kept logical line. Lines are numbered (`L00001`) and
/// 20–300 columns long, so many soft-wrap at 80 and at 120.
struct ReflowCapParityTests {
    struct Measure: CustomStringConvertible {
        var physical: Int
        var logical: Int
        var first: String
        var last: String

        var description: String {
            "physical \(physical), logical \(logical), first \(first), last \(last)"
        }
    }

    static let wide = 120
    static let narrow = 80
    static let rows = 40
    static let scrollback = 10000
    static let lineCount = 8000
    private static let tagLength = 6
    private static let shortest = 20
    private static let lengthSpread = 281
    private static let lengthStep = 37

    /// Line `index` (from 1): its tag, then letters up to its length.
    static func line(_ index: Int) -> String {
        let length = shortest + (index * lengthStep) % lengthSpread
        let tag = "L" + String(repeating: "0", count: max(0, 5 - String(index).count)) + String(index)
        let letters = String(repeating: "abcdefghij", count: length / 10 + 1)
        return String((tag + " " + letters).prefix(length))
    }

    static var bytes: [UInt8] {
        var text = ""
        for index in 1 ... lineCount {
            text += line(index) + "\r\n"
        }
        return Array(text.utf8)
    }

    // MARK: Kite

    static func measure(_ emulator: TerminalEmulator) -> Measure {
        let reader = TerminalBufferReader(screen: emulator.screen)
        var tags: [String] = []
        var startsLine = true
        for number in reader.lineRange {
            guard let line = reader.line(number) else {
                continue
            }
            if startsLine {
                var text = ""
                for column in 0 ..< min(tagLength, line.columns) {
                    text.unicodeScalars.append(contentsOf: line.characters(at: column))
                }
                tags.append(text)
            }
            startsLine = !line.isSoftWrapped
        }
        let kept = tags.filter { $0.hasPrefix("L") }
        return Measure(
            physical: reader.lineRange.count, logical: kept.count, first: kept.first ?? "", last: kept.last ?? ""
        )
    }

    // MARK: SwiftTerm

    static func measure(_ terminal: SwiftTerm.Terminal) -> Measure {
        let top = terminal.buffer.totalLinesTrimmed
        var tags: [String] = []
        var row = top
        while let line = terminal.getScrollInvariantLine(row: row) {
            if !line.isWrapped {
                var text = ""
                for column in 0 ..< min(tagLength, line.count) {
                    text.append(terminal.getCharacter(for: line[column]))
                }
                tags.append(text)
            }
            row += 1
        }
        let kept = tags.filter { $0.hasPrefix("L") }
        return Measure(physical: row - top, logical: kept.count, first: kept.first ?? "", last: kept.last ?? "")
    }

    @Test func fullScrollbackRoundTripKeepsAsManyLogicalLinesAsSwiftTerm() {
        var emulator = TerminalEmulator(columns: Self.wide, rows: Self.rows, scrollbackLines: Self.scrollback)
        let terminal = SwiftTerm.Terminal(
            delegate: ReplaySwiftTermDelegate(),
            options: SwiftTerm.TerminalOptions(cols: Self.wide, rows: Self.rows, scrollback: Self.scrollback)
        )
        let bytes = Self.bytes
        emulator.feed(bytes)
        terminal.feed(byteArray: bytes)
        var kite = [Self.measure(emulator)]
        var swiftTerm = [Self.measure(terminal)]
        for columns in [Self.narrow, Self.wide] {
            emulator.resize(columns: columns, rows: Self.rows)
            terminal.resize(cols: columns, rows: Self.rows)
            kite.append(Self.measure(emulator))
            swiftTerm.append(Self.measure(terminal))
        }
        for (stage, name) in ["fed at 120", "at 80", "back at 120"].enumerated() {
            // The comparison table for the report (brief KE-C item 2).
            print("KE-C reflow | \(name) | kite \(kite[stage]) | swiftTerm \(swiftTerm[stage])")
        }
        #expect(kite[2].logical >= swiftTerm[2].logical)
        #expect(kite[2].last == "L0\(Self.lineCount)")
    }
}
