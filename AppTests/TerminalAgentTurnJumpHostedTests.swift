import AppKit
import CoreKit
@testable import Kite
@testable import TerminalKit
import Testing

/// G7 (FR-TERM-104), hosted: ⌥⌘↑ / ⌥⌘↓ through the app's real main menu (`NSApp.sendEvent`) reach View > Previous /
/// Next Agent Turn, whose action (forwarded as the App's would be for a key project window, which the test host never
/// has: see `KeymapMenuLiveTests+TerminalBlocks`) moves a real Kite terminal view onto the turn and shows its cue,
/// within `keyToScrollBudget`, with the terminal still first responder and nothing sent to the program.
@MainActor
@Suite(.serialized)
struct TerminalAgentTurnJumpHostedTests {
    /// From the key-down to the view on the turn with its cue, the main menu's own dispatch included. Measured
    /// 2026-11-26: 30–52 ms on a quiet machine, 109–119 ms during a full `make test` beside another heavy run, the
    /// jump itself under 1 ms each time: the time is the hosted app's menu dispatch (every menu revalidated), the same
    /// for every menu key. 250 ms keeps the check about this key, not the load.
    private static let keyToScrollBudget: TimeInterval = 0.25
    /// The jump itself (the item's action: the lookup, the scroll and the cue): within one 60 Hz frame.
    private static let jumpBudget: TimeInterval = 0.016
    /// Lines of answer under each turn: more than the view's rows, so every turn can be the top row.
    private static let answerLines = 40

    /// Three agent turns, each an echoed prompt and its answer, placed as the session would place them.
    private static func feedTurns(into grid: TerminalGridView) -> [Int] {
        for turn in 1 ... 3 {
            grid.engine.feed(Array("$ claude\r\n".utf8))
            grid.engine.armAgentTurn()
            grid.engine.feed(Array("> question \(turn)\r\n".utf8))
            grid.engine.confirmAgentTurn()
            grid.engine.closeAgentTurn()
            grid.engine.feed(Array((1 ... answerLines).map { "answer \(turn).\($0)\r\n" }.joined().utf8))
        }
        grid.renderNextFrame()
        return grid.engine.agentTurnLines
    }

    @Test(.tags(.timingBudget), .runsTimingBudget)
    func theKeysMoveTheViewToTheTurnFastAndKeepTheFocus() async throws {
        let terminal = try HostedEngineTerminal(engine: .kite)
        defer { terminal.window.close() }
        let session = try #require(terminal.kiteSession)
        let grid = try #require(terminal.view as? TerminalGridView)
        let lines = Self.feedTurns(into: grid)
        try #require(lines.count == 3)
        let keymap = try await ShortcutRegistry.keymap(for: MainMenuProbe.appKeymapSettings().preset)
        var slowest: TimeInterval = 0
        var slowestJump: TimeInterval = 0
        var timings: [String] = []
        let steps: [(TerminalPromptDirection, Int)] = [(.previous, 2), (.previous, 1), (.previous, 0), (.next, 1)]
        for (direction, index) in steps {
            let action: ShortcutAction = direction == .previous ? .jumpToPreviousAgentTurn : .jumpToNextAgentTurn
            let shortcut = try #require(keymap.shortcut(for: action))
            let item = try MainMenuProbe.upToDateItem(for: shortcut)
            var jump: TimeInterval = 0
            let forwarder = MenuActionForwarder {
                let jumpStart = ProcessInfo.processInfo.systemUptime
                _ = session.jumpToAgentTurn(direction)
                jump = ProcessInfo.processInfo.systemUptime - jumpStart
            }
            let restore = forwarder.swap(into: item)
            let start = ProcessInfo.processInfo.systemUptime
            try NSApp.sendEvent(RealKeyEvent.keyDown(for: shortcut))
            let seconds = ProcessInfo.processInfo.systemUptime - start
            restore()
            slowest = max(slowest, seconds)
            slowestJump = max(slowestJump, jump)
            timings.append("\(Int(seconds * 1000))/\(Int(jump * 1000)) ms")
            #expect(grid.viewport.topLine == lines[index], "\(direction) → turn \(index + 1)")
            #expect(grid.shownTurnCueLine == lines[index])
            #expect(terminal.window.firstResponder === grid, "the terminal kept the keyboard focus")
        }
        print("G7 key → scroll / jump per step: \(timings)") // The measured numbers, for the report.
        #expect(slowest < Self.keyToScrollBudget, "key → scroll / jump per step: \(timings)")
        #expect(slowestJump < Self.jumpBudget, "key → scroll / jump per step: \(timings)")
        #expect(terminal.sentBytes.isEmpty, "bytes: \(terminal.sentBytes)")
    }
}
