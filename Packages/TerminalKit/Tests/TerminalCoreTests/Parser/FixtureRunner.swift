@testable import TerminalCore
import Testing

/// Runs a fixture unsplit, split into two feeds at every byte offset, and one byte at a time; all runs must give
/// the expected actions after adjacent print runs are joined (TE-PAR-02).
enum FixtureRunner {
    static func check(_ fixture: ParserFixture, sourceLocation: SourceLocation = #_sourceLocation) {
        let (unsplit, parser) = run(fixture.bytes, splits: [])
        #expect(
            ActionFormatter.format(unsplit) == fixture.expected,
            "\(fixture.name): unsplit",
            sourceLocation: sourceLocation
        )
        #expect(parser.isInGround == fixture.endsInGround, "\(fixture.name): ground", sourceLocation: sourceLocation)
        let byteAtATime = run(fixture.bytes, splits: Array(fixture.bytes.indices)).actions
        #expect(byteAtATime == unsplit, "\(fixture.name): one byte at a time", sourceLocation: sourceLocation)
        for offset in 0 ... fixture.bytes.count {
            let split = run(fixture.bytes, splits: [offset]).actions
            if split != unsplit {
                Issue.record("\(fixture.name): split at \(offset) differs", sourceLocation: sourceLocation)
                return
            }
        }
    }

    /// Feeds `bytes` into a new parser, starting a new `feed` call at each offset in `splits` (ascending), and
    /// returns the coalesced actions and the parser.
    static func run(_ bytes: [UInt8], splits: [Int]) -> (actions: [TerminalAction], parser: VTParser) {
        var parser = VTParser()
        var actions: [TerminalAction] = []
        var start = 0
        for end in splits + [bytes.count] where end >= start {
            parser.feed(bytes[start ..< end]) { actions.append($0) }
            start = end
        }
        return (coalesced(actions), parser)
    }

    /// Joins adjacent `.printRun` actions; the parser may split a run at a `feed` boundary.
    static func coalesced(_ actions: [TerminalAction]) -> [TerminalAction] {
        guard hasAdjacentPrintRuns(actions) else {
            // The common case (one feed, or a split outside text); skips rebuilding the array.
            return actions
        }
        var result: [TerminalAction] = []
        for action in actions {
            if case let .printRun(next) = action, case let .printRun(previous)? = result.last {
                result[result.count - 1] = .printRun(previous + next)
            } else {
                result.append(action)
            }
        }
        return result
    }

    private static func hasAdjacentPrintRuns(_ actions: [TerminalAction]) -> Bool {
        var previousIsPrint = false
        for action in actions {
            let isPrint = if case .printRun = action {
                true
            } else {
                false
            }
            if isPrint, previousIsPrint {
                return true
            }
            previousIsPrint = isPrint
        }
        return false
    }
}
