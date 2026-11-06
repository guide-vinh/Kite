@testable import TerminalCore
import Testing

/// Scrollback fuzzing at its caps (brief T18 A, TE-SEC-06): styled text of every width, links, short and long lines
/// fed into the small-cap fuzz emulator (`ScreenFuzzConfiguration`: 40 lines, 6000 bytes), with the screen
/// invariants (scrollback within both caps, byte count equal to its lines' sum) and the engine memory bound checked
/// after every piece. Input `i` uses `FuzzConfiguration.seed(base: seed, index: i)`; the long run calls
/// `check(index:)` too.
struct ScrollbackFuzzTests {
    static let seed: UInt64 = 0x5C4E_0000_0000_0021
    /// Inputs in `make test`.
    private static let iterations = 24
    static let pieceCounts: ClosedRange<UInt64> = 150 ... 400
    /// Letters in a long line, so some lines alone weigh a large part of the byte cap.
    static let longLineLengths: ClosedRange<UInt64> = 40 ... 300
    /// One piece in this many is a line break; one in `longLineOneIn` is a long line.
    static let lineBreakOneIn: UInt64 = 3
    static let longLineOneIn: UInt64 = 20

    /// What one input did: its violation, and whether it reached the line cap and the byte cap.
    struct Outcome {
        var violation: String?
        var reachedLineCap = false
        var reachedByteCap = false
    }

    @Test func piecesKeepTheScrollbackWithinItsCaps() {
        var reached = (lines: false, bytes: false)
        for index in 0 ..< Self.iterations {
            let outcome = Self.check(index: index)
            #expect(outcome.violation == nil, "\(outcome.violation ?? "")")
            reached.lines = reached.lines || outcome.reachedLineCap
            reached.bytes = reached.bytes || outcome.reachedByteCap
        }
        // The inputs must reach both caps, or the test would not exceed them.
        #expect(reached.lines)
        #expect(reached.bytes)
    }

    /// Input `index`: its first violation, or `nil`.
    static func violation(index: Int) -> String? {
        check(index: index).violation
    }

    static func check(index: Int) -> Outcome {
        let seed = FuzzConfiguration.seed(base: seed, index: index)
        var random = SplitMix64(seed: seed)
        let size = ScreenFuzzConfiguration.size(forIndex: index)
        var emulator = ScreenFuzzConfiguration.emulator(columns: size.columns, rows: size.rows)
        var outcome = Outcome()
        let count = pieceCounts.lowerBound + random.next() % (pieceCounts.upperBound - pieceCounts.lowerBound + 1)
        for piece in 0 ..< count {
            let firstBefore = emulator.screen.firstLineNumber
            emulator.feed(nextPiece(&random))
            let screen = emulator.screen
            if let violation = ScreenFuzzInvariants.violation(in: screen) ?? EngineMemoryBound.violation(in: screen) {
                outcome.violation = "seed \(seed) index \(index) piece \(piece): \(violation)"
                return outcome
            }
            _ = emulator.takeReplies()
            outcome.reachedLineCap = outcome.reachedLineCap || screen.scrollback.count == screen.scrollback.lineCap
            // Lines were dropped, yet fewer than the line cap are held: the byte cap dropped them.
            let droppedBelowLineCap = screen.firstLineNumber > firstBefore
                && screen.scrollback.count < screen.scrollback.lineCap
            outcome.reachedByteCap = outcome.reachedByteCap || droppedBelowLineCap
        }
        return outcome
    }

    private static func nextPiece(_ random: inout SplitMix64) -> [UInt8] {
        if random.next() % lineBreakOneIn == 0 {
            return ScreenInput.crlf
        }
        if random.next() % longLineOneIn == 0 {
            let span = longLineLengths.upperBound - longLineLengths.lowerBound + 1
            let length = Int(longLineLengths.lowerBound + random.next() % span)
            return ScreenInput.text(String(repeating: "w", count: length)) + ScreenInput.crlf
        }
        return ScrollbackRandomPieces.piece(&random)
    }
}
