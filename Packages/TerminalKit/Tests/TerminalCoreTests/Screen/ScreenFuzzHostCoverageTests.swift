@testable import TerminalCore
import Testing

/// The round B fuzz invariants are not vacuous: the grammar inputs do set titles, push titles, print linked cells,
/// fill and compact the link table and send clipboard writes and reads; and the host check rejects a clipboard write.
struct ScreenFuzzHostCoverageTests {
    private static let sampledInputs = 160

    private struct Coverage {
        var titles = 0
        var stackedTitles = 0
        var linkedCells = 0
        var linkCompactions = 0
        var droppedLinks = 0
        var blockedWrites = 0
        var blockedReads = 0
        var workingDirectories = 0
    }

    @Test func grammarInputsReachTheRoundBState() {
        var coverage = Coverage()
        for index in 0 ..< Self.sampledInputs {
            let seed = FuzzConfiguration.seed(base: ScreenFuzzConfiguration.grammarSeed, index: index)
            var generator = ScreenGrammarGenerator(seed: seed)
            var emulator = ScreenFuzzConfiguration.emulator(columns: 80, rows: 24)
            for case let .bytes(bytes) in generator.makeSteps() {
                emulator.feed(bytes)
                let screen = emulator.screen
                coverage.linkedCells += screen.grid.reduce(0) { total, row in
                    total + row.cells.count(where: { $0.linkID != TerminalCell.noLinkID })
                }
                coverage.stackedTitles += screen.titleStack.isEmpty ? 0 : 1
            }
            let screen = emulator.screen
            coverage.titles += screen.title.isEmpty ? 0 : 1
            coverage.linkCompactions += screen.hyperlinks.compactionCount
            coverage.droppedLinks += screen.droppedHyperlinkCount
            coverage.blockedWrites += screen.blockedClipboardWriteCount
            coverage.blockedReads += screen.blockedClipboardReadCount
            coverage.workingDirectories += screen.workingDirectory == nil ? 0 : 1
        }
        #expect(coverage.titles > 0)
        #expect(coverage.stackedTitles > 0)
        #expect(coverage.linkedCells > 0)
        #expect(coverage.linkCompactions > 0)
        #expect(coverage.droppedLinks > 0)
        #expect(coverage.blockedWrites > 0)
        #expect(coverage.blockedReads > 0)
        #expect(coverage.workingDirectories > 0)
    }

    @Test func hostCheckRejectsAClipboardWrite() {
        var emulator = TerminalEmulator(
            columns: 10,
            rows: 3,
            configuration: TerminalEmulatorConfiguration(clipboardWritePolicy: .allow)
        )
        emulator.feed(OSCInput.bel("52;c;YQ=="))
        #expect(ScreenFuzzInvariants.hostViolation(in: &emulator) != nil)
        emulator.feed(OSCInput.bel("2;fine") + OSCInput.bel("8;;https://x/") + ScreenInput.text("a"))
        #expect(ScreenFuzzInvariants.hostViolation(in: &emulator) == nil)
    }
}
