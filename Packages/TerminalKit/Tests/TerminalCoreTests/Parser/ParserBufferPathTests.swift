@testable import TerminalCore
import Testing

/// Round B1 of brief T17, parser side: the buffer path (`VTParser.feed(_:into:)` with a `VTParserTarget`) hands
/// printable-ASCII runs to `printASCII` instead of `.printRun` actions; once those runs are turned back into print
/// runs and adjacent runs are joined, it must give exactly the actions of the closure path, for any split. The
/// parser's reused buffers (print run, collector) must never leak one sequence into the next.
struct ParserBufferPathTests {
    enum Constants {
        static let seed: UInt64 = 0xB1FA_57A5_C11D_0002
        static let grammarInputs = 40
        static let screenInputs = 40
        static let columns = 12
        static let maxChunk = 9
    }

    @Test func bufferPathGivesTheClosurePathActions() {
        for index in 0 ..< Constants.grammarInputs + Constants.screenInputs {
            let seed = Constants.seed &+ UInt64(index)
            let input: [UInt8]
            if index < Constants.grammarInputs {
                var generator = GrammarInputGenerator(seed: seed)
                input = generator.makeInput()
            } else {
                var generator = FastPathInputGenerator(seed: seed, columns: Constants.columns)
                input = generator.makeInput()
            }
            let expected = FixtureRunner.run(input, splits: [])
            var random = SplitMix64(seed: ~seed)
            var target = RecordingTarget()
            var parser = VTParser()
            var start = 0
            while start < input.count {
                let end = min(start + 1 + Int(random.next() % UInt64(Constants.maxChunk)), input.count)
                input[start ..< end].withUnsafeBufferPointer { _ = parser.feed($0, into: &target) }
                start = end
            }
            #expect(FixtureRunner.coalesced(target.actions) == expected.actions, "input \(index)")
            #expect(parser.isInGround == expected.parser.isInGround, "input \(index)")
            #expect(parser.bufferedByteCount == expected.parser.bufferedByteCount, "input \(index)")
        }
    }

    @Test func reusedBuffersStartEmptyForEachSequence() {
        let tooMany = (0 ... TerminalLimits.maxParameters).map(String.init).joined(separator: ";")
        let input = FixtureBytes.csi + FixtureBytes.text("1;2:3;4 q") + FixtureBytes.csi + FixtureBytes.text("?5h")
            + FixtureBytes.csi + FixtureBytes.text(tooMany + "m") + FixtureBytes.csi + FixtureBytes.text("m")
            + FixtureBytes.text(String(repeating: "é", count: VTParser.retainedPrintRunCapacity * 2))
            + FixtureBytes.lf + FixtureBytes.text("ü") + FixtureBytes.csi + FixtureBytes.text("7m")
        var parser = VTParser()
        let actions = parser.feed(input)
        let expected: [TerminalAction] = [
            .csi(CSISequence(
                parameters: [
                    CSIParameter(value: 1),
                    CSIParameter(value: 2, subParameters: [3]),
                    CSIParameter(value: 4),
                ],
                intermediates: [UInt8(ascii: " ")],
                final: UInt8(ascii: "q")
            )),
            .csi(CSISequence(
                privateMarker: UInt8(ascii: "?"),
                parameters: [CSIParameter(value: 5)],
                final: UInt8(ascii: "h")
            )),
            .csi(CSISequence(final: UInt8(ascii: "m"))),
            .printRun(Array(repeating: "é", count: VTParser.retainedPrintRunCapacity * 2)),
            .execute(FixtureBytes.lf[0]),
            .printRun(["ü"]),
            .csi(CSISequence(parameters: [CSIParameter(value: 7)], final: UInt8(ascii: "m"))),
        ]
        #expect(actions == expected)
        #expect(parser.pendingPrintRun.isEmpty)
        #expect(parser.pendingPrintRun.capacity <= VTParser.retainedPrintRunCapacity)
    }
}

/// Records what the buffer path delivers, ASCII runs as `.printRun`s.
private struct RecordingTarget: VTParserTarget {
    var actions: [TerminalAction] = []
    let isWorkBudgetSpent = false

    mutating func apply(_ action: TerminalAction) {
        actions.append(action)
    }

    mutating func printASCII(_ bytes: UnsafeBufferPointer<UInt8>) {
        #expect(!bytes.isEmpty && bytes.allSatisfy { $0 >= 0x20 && $0 <= 0x7E })
        actions.append(.printRun(bytes.map { Unicode.Scalar($0) }))
    }
}
