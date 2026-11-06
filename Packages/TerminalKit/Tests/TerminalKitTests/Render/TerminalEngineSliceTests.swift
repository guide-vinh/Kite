import Foundation
@testable import TerminalCore
@testable import TerminalKit
import Testing

/// Brief T18 fix round 1, item 1 (F1, SEC-03; ADR 0031 D2): `TerminalEngine.feed` parses a chunk in lock holds of at
/// most `PTYLimits.parseSlice` bytes and about `TerminalLimits.maxFeedWork` cells of work, with the same final
/// state and replies as one parse. Counted holds, no timing.
struct TerminalEngineSliceTests {
    private static let columns = 80
    private static let rows = 24
    private static let slice = PTYLimits.parseSlice
    private static let deviceStatusQuery = Array("\u{1B}[6n".utf8)
    private static let primaryAttributesQuery = Array("\u{1B}[c".utf8)

    /// `count` bytes of letters, with a DSR query at the start, one split across the first slice boundary
    /// (starting two bytes before it), and a DA query at the end.
    private static func input(count: Int) -> [UInt8] {
        var bytes = (0 ..< count).map { UInt8(ascii: "a") + UInt8($0 % 26) }
        bytes.replaceSubrange(0 ..< deviceStatusQuery.count, with: deviceStatusQuery)
        if count >= slice + deviceStatusQuery.count {
            let start = slice - 2
            bytes.replaceSubrange(start ..< start + deviceStatusQuery.count, with: deviceStatusQuery)
        }
        bytes.replaceSubrange(count - primaryAttributesQuery.count ..< count, with: primaryAttributesQuery)
        return bytes
    }

    @Test(arguments: [(slice, 1), (slice + 1, 2), (2 * slice + 100, 3), (4 * slice, 4)])
    func chunkIsParsedInSliceSizedHolds(count: Int, holds: Int) {
        let bytes = Self.input(count: count)
        let engine = TerminalEngine(columns: Self.columns, rows: Self.rows)
        engine.feed(bytes)
        let stats = engine.withState { $0.feedStats }
        #expect(stats.holds == holds)
        #expect(stats.maxBytes <= Self.slice)
        var reference = TerminalEmulator(columns: Self.columns, rows: Self.rows)
        reference.feed(bytes)
        let snapshot = engine.withState { TerminalScreenSnapshot.text(of: $0.emulator.screen, includeScrollback: true) }
        #expect(snapshot == TerminalScreenSnapshot.text(of: reference.screen, includeScrollback: true))
        #expect(engine.takeReplies() == reference.takeReplies())
    }

    /// Four ED 2 at the largest grid are four screens of work: the first hold stops once two of them spent
    /// `maxFeedWork` (two screens), the second parses the rest.
    @Test func amplifyingChunkIsParsedInHoldsOfBoundedWork() {
        let screen = TerminalLimits.maxColumns * TerminalLimits.maxRows
        #expect(TerminalLimits.maxFeedWork == 2 * screen, "the counts below assume a budget of two screens")
        let erase = Array("\u{1B}[2J".utf8)
        let engine = TerminalEngine(columns: TerminalLimits.maxColumns, rows: TerminalLimits.maxRows)
        engine.feed(Array([[UInt8]](repeating: erase, count: 4).joined()))
        let stats = engine.withState { $0.feedStats }
        #expect(stats.holds == 2)
        #expect(stats.maxWork == 2 * screen)
        #expect(stats.maxWork <= TerminalLimits.maxFeedWork
            + TerminalScreen.maxSequenceWork(columns: TerminalLimits.maxColumns, rows: TerminalLimits.maxRows))
    }
}
