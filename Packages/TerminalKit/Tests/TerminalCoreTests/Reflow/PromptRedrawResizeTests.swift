@testable import TerminalCore
import TerminalInputFixtures
import Testing

/// Brief G1-B2 (TEMB limitation B2): a width change while zsh waits at its prompt, then zsh's SIGWINCH redraw,
/// replayed from captured bytes (`ZshResizeCapture`). zsh moves up the rows it counted at the old width, so every line
/// must be on screen or in the scrollback exactly once afterwards, and the cursor after the redrawn prompt.
struct PromptRedrawResizeTests {
    private typealias Check = PromptResizeCheck
    private typealias Input = ScreenInput

    /// A screen with room left (2 lines of history) and a full one that scrolled (30 lines on 24 rows).
    static let historyCounts = [2, 30]

    @Test(arguments: ZshResizeCapture.all, historyCounts)
    func zshRedrawAfterAWidthChangeLeavesEachLineOnce(capture: ZshResizeCase, historyCount: Int) {
        let history = Check.history(historyCount)
        var emulator = Check.started(capture, history: history)
        let before = capture.promptLines.flatMap { Check.wrapped($0, columns: capture.fromColumns) }
        #expect(Check.rows(of: emulator.screen) == history + before, "zsh's start as captured")

        emulator.resize(columns: capture.toColumns, rows: ZshResizeCapture.rows)
        emulator.feed(capture.winchBytes)

        let after = capture.promptLines.flatMap { Check.wrapped($0, columns: capture.toColumns) }
        #expect(Check.rows(of: emulator.screen) == history + after)
        let lastLine = capture.promptLines.last ?? ""
        let lastLineRows = Check.wrapped(lastLine, columns: capture.toColumns).count
        let expectedColumn = lastLine.count - (lastLineRows - 1) * capture.toColumns
        let row = history.count + after.count - 1 - emulator.screen.scrollbackCount
        #expect(emulator.screen.cursor == TerminalCursorPosition(row: row, column: expectedColumn))
    }

    /// The width change alone, before zsh redraws: the line editor's line keeps its rows (cropped when narrowing,
    /// padded when widening), the cursor its row and its column clamped; the lines above are wrapped again.
    @Test(arguments: ZshResizeCapture.all)
    func theLineEditorsLineKeepsItsRowsUntilTheRedraw(capture: ZshResizeCase) {
        let history = Check.history(2)
        var emulator = Check.started(capture, history: history)
        let before = Check.rows(of: emulator.screen)
        let cursor = emulator.screen.cursor
        emulator.resize(columns: capture.toColumns, rows: ZshResizeCapture.rows)
        #expect(Check.rows(of: emulator.screen) == before.map { Check.trimmed(String($0.prefix(capture.toColumns))) })
        let column = min(cursor.column, capture.toColumns - 1)
        #expect(emulator.screen.cursor == TerminalCursorPosition(row: cursor.row, column: column))
    }

    /// Without a line editor waiting (bracketed paste off) nobody redraws the cursor's line, so it is wrapped again
    /// like every other line and nothing it printed is cropped.
    @Test func withoutALineEditorTheCursorLineIsWrappedAgain() {
        let history = Check.history(2)
        let prompt = ZshResizeCapture.prompt
        var emulator = TerminalEmulator(columns: ZshResizeCapture.wide, rows: ZshResizeCapture.rows)
        emulator.feed(Check.historyBytes(history) + Array(prompt.utf8))
        emulator.resize(columns: ZshResizeCapture.narrow, rows: ZshResizeCapture.rows)
        #expect(Check.rows(of: emulator.screen) == history + Check.wrapped(prompt, columns: ZshResizeCapture.narrow))
        let column = prompt.count - ZshResizeCapture.narrow
        #expect(emulator.screen.cursor == TerminalCursorPosition(row: history.count + 1, column: column))
    }

    /// A full-screen program on the alternate screen while the width changes: its rows are cropped, not wrapped
    /// again; the normal screen is wrapped again underneath and comes back whole, the cursor below the command.
    @Test(arguments: historyCounts)
    func alternateScreenIsCroppedAndTheNormalScreenComesBackWhole(historyCount: Int) {
        let history = Check.history(historyCount)
        let command = "vim"
        let longRow = String(repeating: "A", count: ZshResizeCapture.wide - 1)
        var emulator = Check.started(ZshResizeCapture.shrink, history: history)
        emulator.feed(Input.text(command) + Input.csi("?2004l") + Input.crlf)
        emulator.feed(Input.csi("?1049h") + Input.csi("H") + Input.csi("2J") + Input.csi("?2004h"))
        emulator.feed(Input.text(longRow) + Input.crlf + Input.text("alternate row 2"))

        emulator.resize(columns: ZshResizeCapture.narrow, rows: ZshResizeCapture.rows)
        let shown = Check.shownRows(of: emulator.screen)
        #expect(Array(shown.prefix(2)) == [String(longRow.prefix(ZshResizeCapture.narrow)), "alternate row 2"])
        let blankBelow = shown.dropFirst(2).allSatisfy(\.isEmpty)
        #expect(blankBelow)
        let commandRows = Check.wrapped(ZshResizeCapture.prompt + command, columns: ZshResizeCapture.narrow)
        #expect(Check.rows(of: emulator.screen) == history + commandRows)

        emulator.feed(Input.csi("?1049l"))
        #expect(Check.rows(of: emulator.screen) == history + commandRows)
        let row = history.count + commandRows.count - emulator.screen.scrollbackCount
        #expect(emulator.screen.cursor == TerminalCursorPosition(row: row, column: 0))
    }
}
