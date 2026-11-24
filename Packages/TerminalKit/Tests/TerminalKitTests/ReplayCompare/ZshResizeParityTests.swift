import SwiftTerm
import TerminalCore
import TerminalInputFixtures
import Testing

/// Brief G1-B2: the captured zsh resizes (`ZshResizeCapture`) fed to TerminalCore and to SwiftTerm (the reference
/// engine, pinned and unpatched; public API only). Both screens must match exactly (text, attributes, cursor, modes)
/// after the width change and again after zsh's SIGWINCH redraw. TerminalCore's own exact assertions are in
/// `PromptRedrawResizeTests`.
struct ZshResizeParityTests {
    /// A screen with room left and a full one that scrolled.
    static let historyCounts = [2, 30]

    @Test(arguments: ZshResizeCapture.all, historyCounts)
    func bothEnginesShowTheSameScreenAfterTheResizeAndTheRedraw(capture: ZshResizeCase, historyCount: Int) {
        let history = (0 ..< historyCount).map { "history line \($0 + 1)\r\n" }.joined()
        let start = Array(history.utf8) + capture.startBytes
        var emulator = TerminalEmulator(columns: capture.fromColumns, rows: ZshResizeCapture.rows)
        let delegate = ReplaySwiftTermDelegate()
        let options = SwiftTerm.TerminalOptions(cols: capture.fromColumns, rows: ZshResizeCapture.rows)
        let terminal = SwiftTerm.Terminal(delegate: delegate, options: options)
        emulator.feed(start)
        terminal.feed(byteArray: start)

        emulator.resize(columns: capture.toColumns, rows: ZshResizeCapture.rows)
        terminal.resize(cols: capture.toColumns, rows: ZshResizeCapture.rows)
        #expect(differences(emulator, terminal, delegate, checkpoint: 0).isEmpty, "after the width change")

        emulator.feed(capture.winchBytes)
        terminal.feed(byteArray: capture.winchBytes)
        #expect(differences(emulator, terminal, delegate, checkpoint: 1).isEmpty, "after zsh's redraw")
    }

    private func differences(
        _ emulator: TerminalEmulator,
        _ terminal: SwiftTerm.Terminal,
        _ delegate: ReplaySwiftTermDelegate,
        checkpoint: Int
    ) -> [ReplayDifference] {
        ReplayStateDiff.differences(
            ours: KiteReplayState.state(of: emulator),
            swiftTerm: SwiftTermReplayState.state(of: terminal, delegate: delegate),
            checkpoint: checkpoint
        )
    }
}
