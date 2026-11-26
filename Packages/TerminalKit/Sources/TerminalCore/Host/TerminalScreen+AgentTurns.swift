import Foundation

/// Agent turn marks (G7, FR-TERM-103), placed by the host, never by a sequence from the program.
///
/// - `armAgentTurn()` (a submit key while a program has the foreground, `TerminalAgentTurnRule.armsTurn`) opens a
///   window; an open one is closed first. Nothing on the alternate screen.
/// - While it is open, each print puts the pending mark on the topmost row printed on so far
///   (`TerminalAgentTurnRule.movesCandidate`). The mark lives in the row's `TerminalShellRowMarks`, so it moves with
///   the row as the screen scrolls, enters the scrollback with it and leaves with it when the caps drop it. Once it
///   left the screen it is final; a candidate that was erased is gone.
/// - `confirmAgentTurn()` (the program is Claude Code or Codex) lets `closeAgentTurn()` turn the pending mark into
///   a turn; closing unconfirmed, or `cancelAgentTurn()`, removes it. The host closes the window after
///   `TerminalKitTiming.agentTurnWindow`; a screen switch, ED 2 / ED 3, Clear Terminal and a resize close it at once
///   (a full repaint's first row, or the alternate screen, is no turn). RIS drops the window and its marks.
/// - A reflow keeps the turns: they are row marks, merged like the prompt marks (`TerminalShellRowMarks.merged`).
extension TerminalScreen {
    mutating func armAgentTurn() {
        closeAgentTurn()
        guard !isAlternateScreenActive else {
            return
        }
        agentTurnWindow = TerminalAgentTurnWindow(firstLine: firstLineNumber + scrollback.count)
    }

    mutating func confirmAgentTurn() {
        agentTurnWindow?.isConfirmed = true
    }

    /// Commits the pending mark when the turn was confirmed, else removes it; nothing without a window.
    mutating func closeAgentTurn() {
        guard let window = agentTurnWindow else {
            return
        }
        agentTurnWindow = nil
        settlePendingAgentTurn(since: window.firstLine, commit: window.isConfirmed)
    }

    /// Removes the pending mark and closes the window (the program is no agent).
    mutating func cancelAgentTurn() {
        guard let window = agentTurnWindow else {
            return
        }
        agentTurnWindow = nil
        settlePendingAgentTurn(since: window.firstLine, commit: false)
    }

    /// Whether a turn is armed and not closed yet (tests and the engine).
    public var isAgentTurnArmed: Bool {
        agentTurnWindow != nil
    }

    /// The absolute lines of the normal screen's and its scrollback's agent turns, oldest first.
    public func agentTurnLines() -> [Int] {
        var lines = scrollbackMarks.entries.filter(\.marks.isAgentTurn).map(\.line)
        let normalGrid = isAlternateScreenActive ? inactiveGrid : grid
        let screenFirstLine = firstLineNumber + scrollback.count
        for row in normalGrid.indices where normalGrid[row].shellMarks.isAgentTurn {
            lines.append(screenFirstLine + row)
        }
        return lines
    }

    /// The print path calls this before writing on the cursor's row while a window is open.
    mutating func noteAgentTurnPrint() {
        guard var window = agentTurnWindow else {
            return
        }
        let row = cursor.row
        var current: Int?
        if window.hasCandidate {
            guard let onScreen = pendingAgentTurnRow(hint: window.candidateRow) else {
                return // It left the screen (final) or was erased.
            }
            current = onScreen
        }
        if TerminalAgentTurnRule.movesCandidate(printedRow: row, candidateRow: current) {
            if let current {
                grid[current].shellMarks.clearPendingAgentTurn()
            }
            grid[row].shellMarks.markPendingAgentTurn()
            current = row
        }
        window.hasCandidate = true
        window.candidateRow = current
        agentTurnWindow = window
    }

    /// The screen row holding the pending mark: `hint` when it still does, else the first row that does.
    private func pendingAgentTurnRow(hint: Int?) -> Int? {
        if let hint, grid.indices.contains(hint), grid[hint].shellMarks.isPendingAgentTurn {
            return hint
        }
        return grid.indices.first { grid[$0].shellMarks.isPendingAgentTurn }
    }

    /// Commits or removes the pending mark on the screen and on the scrollback lines at or after `firstLine`.
    private mutating func settlePendingAgentTurn(since firstLine: Int, commit: Bool) {
        let change: (inout TerminalShellRowMarks) -> Void = { marks in
            if commit {
                marks.commitPendingAgentTurn()
            } else {
                marks.clearPendingAgentTurn()
            }
        }
        for row in grid.indices where grid[row].shellMarks.isPendingAgentTurn {
            change(&grid[row].shellMarks)
        }
        for line in scrollbackMarks.settlePendingAgentTurns(atOrAfter: firstLine, change) {
            let index = line - firstLineNumber
            if index >= 0, index < scrollback.count {
                scrollback.updateShellMarks(at: index, change)
            }
        }
    }
}
