import Foundation
import TerminalCore
import Testing

/// Replays every committed `.termrec` (found by listing the fixture directory) through `VTParser`.
@Suite("Session replay")
struct SessionReplayTests {
    /// A deterministic odd-size schedule, cycled.
    private static let oddSizes = ReplayChunking.fixedSizes([1, 3, 7, 13, 31, 2, 64])
    private static let names = SessionFixtures.recordingNames()

    @Test func fixtureDirectoryHasRecordings() {
        #expect(!Self.names.isEmpty, "no .termrec in Fixtures/sessions")
    }

    @Test(arguments: names)
    func everyChunkingGivesTheSameActions(name: String) throws {
        let replayer = try TermRecordingReplayer(recording: SessionFixtures.loadRecording(named: name))
        let recorded = replayer.actions(chunking: .asRecorded).actions
        #expect(!recorded.isEmpty)
        for chunking in [ReplayChunking.whole, .byteAtATime, Self.oddSizes] {
            #expect(replayer.actions(chunking: chunking).actions == recorded, "\(name): \(chunking)")
        }
    }

    @Test(arguments: names)
    func parserEndsInGround(name: String) throws {
        let replayer = try TermRecordingReplayer(recording: SessionFixtures.loadRecording(named: name))
        #expect(replayer.actions(chunking: .asRecorded).parser.isInGround)
    }

    @Test(arguments: names)
    func resizesAreDeliveredInOrder(name: String) throws {
        let recording = try SessionFixtures.loadRecording(named: name)
        var delivered: [TermRecordingSize] = []
        TermRecordingReplayer(recording: recording).replay(chunking: .byteAtATime, onAction: { _ in }) {
            delivered.append($0)
        }
        #expect(delivered == recording.resizes)
    }

    @Test(arguments: names)
    func programFactsHold(name: String) throws {
        let recording = try SessionFixtures.loadRecording(named: name)
        let facts = try #require(SessionFixtureFact.expected[name], "\(name): no facts declared")
        let lines = SequenceInventory.lines(for: TermRecordingReplayer(recording: recording).actions(chunking: .whole)
            .actions)
        for fact in facts {
            #expect(fact.holds(in: recording, inventory: lines), "\(name): \(fact.rawValue)")
        }
    }

    /// Compares the sequence inventory with `<name>.sequences.txt`. On mismatch writes `<name>.sequences.actual`
    /// and fails; `KITE_UPDATE_SNAPSHOTS=1` rewrites the golden instead.
    @Test(arguments: names)
    func sequenceInventoryMatchesGolden(name: String) throws {
        let recording = try SessionFixtures.loadRecording(named: name)
        let actual = SequenceInventory.text(for: TermRecordingReplayer(recording: recording)
            .actions(chunking: .asRecorded).actions)
        let golden = SessionFixtures.directory.appending(path: name + SessionFixtures.inventorySuffix)
        let actualFile = SessionFixtures.directory.appending(path: name + SessionFixtures.inventoryActualSuffix)
        if SessionRecordingSwitch.isSnapshotUpdateRequested {
            try actual.write(to: golden, atomically: true, encoding: .utf8)
            return
        }
        // A missing golden reads as empty, which fails below and writes the `.actual` to review.
        let expected = (try? String(contentsOf: golden, encoding: .utf8)) ?? ""
        if actual == expected {
            return
        }
        try actual.write(to: actualFile, atomically: true, encoding: .utf8)
        Issue.record("\(name): sequence inventory differs; see \(actualFile.lastPathComponent)")
    }
}
