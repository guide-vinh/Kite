@testable import TerminalKit
import Testing

/// DECSCUSR and RIS found in SwiftTerm's input (`TerminalCursorStyleScanner`), whole or split over chunks.
struct TerminalCursorStyleScannerTests {
    private static func scan(_ chunks: [String]) -> [TerminalCursorStyleScanner.Event?] {
        var scanner = TerminalCursorStyleScanner()
        return chunks.map { scanner.scan(Array($0.utf8)) }
    }

    @Test(arguments: [("\u{1B}[0 q", 0), ("\u{1B}[ q", 0), ("\u{1B}[2 q", 2), ("\u{1B}[6 q", 6), ("\u{1B}[3;9 q", 3)])
    func decscusrReportsItsFirstParameter(sequence: String, number: Int) {
        #expect(Self.scan(["text " + sequence + " more"]) == [.setStyle(number)])
    }

    @Test func fullResetIsReported() {
        #expect(Self.scan(["a\u{1B}cb"]) == [.reset])
    }

    @Test func theLastEventOfAChunkWins() {
        #expect(Self.scan(["\u{1B}[2 q\u{1B}[0 q"]) == [.setStyle(0)])
        #expect(Self.scan(["\u{1B}[0 q\u{1B}c\u{1B}[4 q"]) == [.setStyle(4)])
    }

    @Test func aSequenceSplitAtEveryByteIsFound() {
        let sequence = "\u{1B}[12 q"
        let chunks = sequence.map { String($0) }
        #expect(Self.scan(chunks).last == .setStyle(12))
        #expect(Self.scan(chunks).dropLast().allSatisfy { $0 == nil })
    }

    @Test(arguments: [
        "\u{1B}[?2 q", // private marker
        "\u{1B}[2!q", // another intermediate
        "\u{1B}[2 p", // another final
        "\u{1B}[2q", // no space
        "\u{1B}[2 \u{18}q", // cancelled
        "\u{1B}]0;title\u{07} q", // an OSC, then plain text
        "[2 q", // no ESC
    ])
    func otherSequencesAreNotDECSCUSR(text: String) {
        #expect(Self.scan([text]) == [nil])
    }

    @Test func aHugeParameterStaysBounded() {
        let digits = String(repeating: "9", count: 50)
        #expect(Self.scan(["\u{1B}[\(digits) q"]) == [.setStyle(TerminalKitLimits.maxScannedCursorStyleParameter)])
    }

    @Test func anEscapeInsideASequenceStartsANewOne() {
        #expect(Self.scan(["\u{1B}[2\u{1B}[5 q"]) == [.setStyle(5)])
    }
}
