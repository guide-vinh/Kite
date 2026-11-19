import AppKit
import TerminalCore

/// Text selection on the own terminal view (brief T11 B, TE-IN-09, ADR 0031 D7). The selection is a
/// `TerminalSelection` over absolute line numbers, so it stays on its text while output scrolls; it is cleared on
/// a resize, a screen switch and when output changes the selected text (`followOutput`, `+SelectionKeeping`, KE-A).
extension TerminalGridView {
    /// True when at least one cell is selected.
    var hasSelection: Bool {
        selection.map { !$0.isEmpty } ?? false
    }

    /// Replaces the selection and redraws when it changed.
    func setSelection(_ newSelection: TerminalSelection?) {
        guard newSelection != selection else {
            return
        }
        selection = newSelection
        invalidate([bounds])
        accessibilitySelectionDidChange()
    }

    /// Select All: the scrollback and the screen (the screen only on the alternate screen).
    @objc override func selectAll(_: Any?) {
        setSelection(TerminalSelection.all(in: engine.reader()))
    }

    /// A left press that selects: click count 1/2/3 → character/word/line, ⌥ → rectangle (linear while the program
    /// tracks the mouse, KE-A), Shift extends the
    /// current selection. A plain click leaves an empty selection: nothing is highlighted or copied, and it is the
    /// anchor a later Shift-click extends from.
    func beginSelection(with event: NSEvent, at point: CGPoint) {
        mouse.gesture = .selecting
        mouse.dragPoint = point
        let reader = engine.reader()
        if event.modifierFlags.contains(.shift), var current = selection {
            current.extend(to: textPosition(at: point, granularity: current.granularity), in: reader)
            setSelection(current)
            return
        }
        let granularity = TerminalMouseRouter.granularity(clickCount: event.clickCount)
        let started = TerminalSelection.begin(
            at: textPosition(at: point, granularity: granularity),
            granularity: granularity,
            rectangular: TerminalMouseRouter.selectsRectangle(flags: event.modifierFlags, modes: engine.modes),
            in: reader
        )
        setSelection(started)
    }

    /// A drag while selecting: the free end follows the pointer.
    func extendSelection(to point: CGPoint) {
        mouse.dragPoint = point
        guard var current = selection else {
            return
        }
        current.extend(to: textPosition(at: point, granularity: current.granularity), in: engine.reader())
        setSelection(current)
    }

    /// The absolute text position under `point` (view coordinates, clamped to the grid): a caret boundary rounded
    /// to the nearest cell edge for `.character`, the cell under the pointer for `.word` and `.line`.
    func textPosition(at point: CGPoint, granularity: TerminalSelectionGranularity) -> TerminalTextPosition {
        let metrics = renderer.metrics
        let rowCount = max(drawnRows.count, 1)
        let columns = drawnRows.first?.row.columns ?? 0
        let row = min(max(Int((point.y / metrics.cellHeight).rounded(.down)), 0), rowCount - 1)
        let x = point.x / metrics.cellWidth
        let column = granularity == .character
            ? min(max(Int(x.rounded()), 0), columns)
            : min(max(Int(x.rounded(.down)), 0), max(columns - 1, 0))
        return TerminalTextPosition(line: viewport.topLine + row, column: column)
    }
}
