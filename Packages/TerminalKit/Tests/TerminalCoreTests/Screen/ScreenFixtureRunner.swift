import Foundation
import TerminalCore
import Testing

/// Runs a screen fixture unsplit, one byte at a time, and split into two feeds (at every offset for inputs up to
/// `maxExhaustiveSplitBytes`, else at `sampledSplitCount` seeded offsets); every run must give the same snapshot
/// bytes, and the unsplit snapshot must match the golden file.
enum ScreenFixtureRunner {
    static let maxExhaustiveSplitBytes = 256
    static let sampledSplitCount = 16
    static let splitSeed: UInt64 = 0x5C4E_0000_0000_0001

    static func check(_ fixture: ScreenFixture, sourceLocation: SourceLocation = #_sourceLocation) {
        let unsplit = snapshot(fixture, splits: [])
        let byteAtATime = snapshot(fixture, splits: Array(fixture.bytes.indices))
        #expect(
            Array(byteAtATime.utf8) == Array(unsplit.utf8),
            "\(fixture.name): one byte at a time differs",
            sourceLocation: sourceLocation
        )
        for offset in splitOffsets(byteCount: fixture.bytes.count) {
            let split = snapshot(fixture, splits: [offset])
            if Array(split.utf8) != Array(unsplit.utf8) {
                Issue.record("\(fixture.name): split at \(offset) differs", sourceLocation: sourceLocation)
                break
            }
        }
        ScreenGolden.check(unsplit, name: fixture.name, sourceLocation: sourceLocation)
    }

    /// Feeds the fixture into a new emulator, starting a new `feed` at each offset in `splits` (ascending).
    static func emulator(_ fixture: ScreenFixture, splits: [Int]) -> TerminalEmulator {
        var emulator = TerminalEmulator(columns: fixture.columns, rows: fixture.rows)
        var start = 0
        for end in splits + [fixture.bytes.count] where end >= start {
            emulator.feed(fixture.bytes[start ..< end])
            start = end
        }
        return emulator
    }

    static func snapshot(_ fixture: ScreenFixture, splits: [Int]) -> String {
        TerminalScreenSnapshot.text(
            of: emulator(fixture, splits: splits).screen,
            includeScrollback: fixture.includeScrollback
        )
    }

    private static func splitOffsets(byteCount: Int) -> [Int] {
        guard byteCount > maxExhaustiveSplitBytes else {
            return Array(0 ... byteCount)
        }
        var random = SplitMix64(seed: splitSeed)
        return (0 ..< sampledSplitCount).map { _ in Int(random.next() % UInt64(byteCount + 1)) }
    }
}
