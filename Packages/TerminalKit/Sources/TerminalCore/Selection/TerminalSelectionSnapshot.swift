import Foundation

/// The selected text of a selection's on-screen lines (brief KE-A, the SEL1 rule on the own engine): output keeps the
/// selection while the selected characters stay the same (colours are ignored), so a program that rewrites a selected
/// row with the same text (a spinner frame, an Ink live region, a fullscreen frame) does not take it away.
///
/// Scrollback lines never change, so only the on-screen lines are kept. A check reads only the lines that may have
/// changed: the selected dirty rows (every on-screen selected line when all rows may have changed) and, once, the
/// lines that left the screen since the last check (a row edited and scrolled out in one frame is not reported dirty).
/// It never reads the whole selection: a Select All over a full scrollback costs at most the screen's rows.
public struct TerminalSelectionSnapshot: Sendable, Equatable {
    public let selection: TerminalSelection
    /// The screen as of the last read or check; a check on a screen of another size or kind clears the selection.
    public private(set) var screen: TerminalSelectionScreen
    /// Line number → selected text of that line, for the lines on screen at the last read.
    private var texts: [Int: String] = [:]
    /// Lines read by the last `init` or `keeps(after:scrollbackCleared:on:reader:)` (a seam for the cost tests).
    public private(set) var linesRead = 0

    /// Reads the selected text of `selection`'s lines on `reader`'s screen.
    public init(selection: TerminalSelection, reader: TerminalBufferReader) {
        self.selection = selection
        screen = TerminalSelectionScreen(reader: reader)
        let screenLines = screen.screenFirstLine ..< screen.screenFirstLine + screen.rows
        for line in selection.lineRange.clamped(to: screenLines) {
            texts[line] = Self.text(of: selection, line: line, in: reader)
        }
        linesRead = texts.count
    }

    /// True when the selection is kept after output that changed `dirtyRows` (screen rows; nil when every row may
    /// have changed), now that the screen is `newScreen`. False when the screen changed size or kind (resize, main ↔
    /// alternate), the selection's first line left the buffer (caps, ED 3, RIS), the scrollback was cleared under it,
    /// or the text of a line read again differs. `reader` (the buffer now) is only called when a line must be read.
    public mutating func keeps(
        after dirtyRows: IndexSet?,
        scrollbackCleared: Bool,
        on newScreen: TerminalSelectionScreen,
        reader: () -> TerminalBufferReader
    ) -> Bool {
        linesRead = 0
        guard newScreen.hasSameShape(as: screen),
              !selection.isAffected(
                  by: TerminalScreenChanges(scrollbackCleared: scrollbackCleared),
                  screenFirstLine: newScreen.screenFirstLine,
                  firstLineNumber: newScreen.firstLineNumber
              )
        else {
            return false
        }
        let lines = linesToRead(dirtyRows: dirtyRows, on: newScreen)
        screen = newScreen
        guard !lines.isEmpty else {
            return true
        }
        let buffer = reader()
        for line in lines {
            linesRead += 1
            guard Self.text(of: selection, line: line, in: buffer) == texts[line] else {
                return false
            }
            if line < newScreen.screenFirstLine {
                texts[line] = nil // In the scrollback now: it cannot change any more.
            }
        }
        return true
    }

    /// The lines a check reads: those that left the screen, then the selected dirty (or all) on-screen lines.
    private func linesToRead(dirtyRows: IndexSet?, on newScreen: TerminalSelectionScreen) -> [Int] {
        let first = newScreen.screenFirstLine
        var lines = texts.keys.filter { $0 < first }
        let screenLines = first ..< first + newScreen.rows
        let selected = selection.lineRange.clamped(to: screenLines)
        if let dirtyRows {
            lines += dirtyRows.map { first + $0 }.filter { selected.contains($0) }
        } else {
            lines += selected
        }
        return lines
    }

    /// The selected text of one line (its part of the copied text).
    private static func text(of selection: TerminalSelection, line: Int, in reader: TerminalBufferReader) -> String {
        TerminalSelectionText.text(of: selection, in: reader, lines: line ..< line + 1)
    }
}
