import AppKit
import SwiftTerm

/// Brief SEL1: selecting text while a program redraws, as Claude Code does (vendor code untouched; SwiftTerm v1.19.0
/// `MacTerminalView.swift`).
/// - SwiftTerm drops the selection before every chunk of output (`feedPrepare()`) and on every line feed
///   (`linefeed(source:)`) while mouse reporting is allowed, so a spinner tick took it away, even in the middle of a
///   drag. The view parses output with reporting not allowed (`feedKeepingSelection`) and checks the selection a moment
///   later instead: kept while its text is unchanged, moved up with its lines when a full scrollback drops lines,
///   cleared when its text changed, its first line left the buffer or the screen switched (iTerm2's rule).
/// - SwiftTerm starts a drag's selection at the first drag event, not at the press: the press's cell is the anchor.
/// - While the program tracks the mouse, SwiftTerm lets only Shift select; Option-drag selects too (as in
///   iTerm2). A plain drag still goes to the program [design choice, DECISIONS 2026-11-19 SEL1].
/// Selected text is never logged.
extension KiteTerminalView {
    /// SwiftTerm's own feed of a chunk of output, with mouse reporting not allowed while it is parsed, so SwiftTerm
    /// leaves the selection alone; `queueSelectionCheck()` judges it afterwards.
    func feedKeepingSelection(_ output: ArraySlice<UInt8>) {
        let allowsReporting = allowMouseReporting
        allowMouseReporting = false
        super.dataReceived(slice: output)
        allowMouseReporting = allowsReporting
    }

    /// Mouse down, before SwiftTerm sees it.
    func beginSelectionPress(with event: NSEvent) {
        selectionKeeping.pressAnchor = nil
        let flags = event.modifierFlags
        if programReceivesPress(flags: flags) {
            guard flags.contains(.option) else {
                return
            }
            allowMouseReporting = false
            selectionKeeping.restoresMouseReporting = true
        }
        guard event.clickCount == 1, !(flags.contains(.shift) && selectionActive), let cell = bufferCell(of: event)
        else {
            return
        }
        selectionKeeping.pressAnchor = Position(col: cell.column, row: cell.row)
    }

    /// Mouse dragged, before SwiftTerm: the first drag of a local press starts the selection at the press's cell, and
    /// SwiftTerm extends it to the pointer.
    func anchorSelectionDrag() {
        guard let anchor = selectionKeeping.pressAnchor else {
            return
        }
        selectionKeeping.pressAnchor = nil
        guard !selection.active else {
            return
        }
        selection.setSoftStart(bufferPosition: anchor)
        selection.startSelection()
    }

    /// Mouse up, after SwiftTerm: reporting back on after an Option-press, and the selection recorded as made.
    func endSelectionPress() {
        selectionKeeping.pressAnchor = nil
        if selectionKeeping.restoresMouseReporting {
            selectionKeeping.restoresMouseReporting = false
            allowMouseReporting = true
        }
        recordSelection()
    }

    /// After a chunk of output: one check is queued, a moment later, so a frame that spans two reads is judged whole.
    func queueSelectionCheck() {
        guard selection.active, !selectionKeeping.isCheckQueued else {
            return
        }
        selectionKeeping.isCheckQueued = true
        Task { @MainActor [weak self] in
            // A cancelled sleep only ends the wait early; the check runs either way.
            try? await Task.sleep(for: TerminalKitTiming.selectionOutputCheckDelay)
            self?.selectionKeeping.isCheckQueued = false
            self?.keepSelectionAfterOutput()
        }
    }

    /// Keeps, moves or clears the selection after output (see the type comment). During a press the user owns it; a
    /// selection changed since the last check (Select All, a menu item) is recorded as it is now.
    func keepSelectionAfterOutput() {
        let terminal = getTerminal()
        guard selection.active else {
            selectionKeeping.snapshot = nil
            return
        }
        if terminal.synchronizedOutputActive {
            queueSelectionCheck()
            return
        }
        guard !selectionPress.isPressed else {
            return
        }
        guard let snapshot = selectionKeeping.snapshot, snapshot.start == selection.start, snapshot.end == selection.end
        else {
            recordSelection()
            return
        }
        guard snapshot.buffer == ObjectIdentifier(terminal.buffer),
              let ends = snapshot.ends(afterLinesTrimmed: terminal.buffer.totalLinesTrimmed)
        else {
            clearKeptSelection()
            return
        }
        if ends.start != selection.start || ends.end != selection.end {
            selection.setSelection(start: ends.start, end: ends.end)
        }
        guard selection.getSelectedText() == snapshot.text else {
            clearKeptSelection()
            return
        }
        recordSelection()
    }

    private func clearKeptSelection() {
        selectionKeeping.snapshot = nil
        selection.selectNone()
    }

    private func recordSelection() {
        guard selection.active else {
            selectionKeeping.snapshot = nil
            return
        }
        let buffer = getTerminal().buffer
        selectionKeeping.snapshot = SwiftTermSelectionSnapshot(
            start: selection.start, end: selection.end, text: selection.getSelectedText(),
            linesTrimmed: buffer.totalLinesTrimmed, buffer: ObjectIdentifier(buffer)
        )
    }

    /// The program gets this press: it tracks the mouse, and Shift does not bypass it (SwiftTerm's own rule).
    private func programReceivesPress(flags: NSEvent.ModifierFlags) -> Bool {
        let terminal = getTerminal()
        let shiftBypasses = flags.contains(.shift) && !terminal.mouseShiftCapture
        return allowMouseReporting && terminal.mouseMode != .off && !shiftBypasses
    }
}
