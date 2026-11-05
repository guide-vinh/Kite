import AppKit
import TerminalCore

/// Mouse reports to the program (brief T11 B, TE-IN-07): presses, motion (once per cell) and releases of the
/// button that was pressed, encoded by `MouseEncoder` for the modes now, sent through `send` without moving the
/// viewport (reporting only runs at the live bottom).
extension TerminalGridView {
    /// Starts a reporting gesture for `button` when reporting is active; false when the press is not reported.
    func beginReporting(_ button: MouseButton, with event: NSEvent, at point: CGPoint) -> Bool {
        let modes = engine.modes
        let shift = event.modifierFlags.contains(.shift)
        guard mouse.gesture == nil,
              TerminalMouseRouter.reports(modes: modes, shiftHeld: shift, isAtBottom: viewport.isAtBottom)
        else {
            return false
        }
        mouse.gesture = .reporting(button)
        let cell = gridCell(at: point)
        mouse.lastReportedCell = cell
        report(.press, button, at: cell, modifiers: event.modifierFlags, modes: modes)
        return true
    }

    /// A drag of `button` while it reports; false when that button is not reporting.
    func continueReporting(_ button: MouseButton, with event: NSEvent) -> Bool {
        guard mouse.gesture == .reporting(button) else {
            return false
        }
        reportMotion(button, with: event, at: convert(event.locationInWindow, from: nil))
        return true
    }

    /// The release of `button` while it reports; false when that button is not reporting.
    func finishReporting(_ button: MouseButton, with event: NSEvent) -> Bool {
        guard mouse.gesture == .reporting(button) else {
            return false
        }
        mouse.gesture = nil
        reportRelease(button, with: event, at: convert(event.locationInWindow, from: nil))
        return true
    }

    /// Motion with `button` held (`.none`: no button), reported once per cell; the mode decides whether it is sent.
    func reportMotion(_ button: MouseButton, with event: NSEvent, at point: CGPoint) {
        let cell = gridCell(at: point)
        guard cell != mouse.lastReportedCell else {
            return
        }
        mouse.lastReportedCell = cell
        report(.motion, button, at: cell, modifiers: event.modifierFlags, modes: engine.modes)
    }

    func reportRelease(_ button: MouseButton, with event: NSEvent, at point: CGPoint) {
        let cell = gridCell(at: point)
        mouse.lastReportedCell = nil
        report(.release, button, at: cell, modifiers: event.modifierFlags, modes: engine.modes)
    }

    /// Encodes and sends one report (nothing when the encoder does not report it).
    func report(
        _ kind: MouseEventKind, _ button: MouseButton, at cell: TerminalCursorPosition,
        modifiers: NSEvent.ModifierFlags, modes: TerminalModes
    ) {
        let event = MouseEvent(
            kind: kind, button: button, column: cell.column, row: cell.row,
            modifiers: TerminalMouseRouter.modifiers(from: modifiers)
        )
        guard let bytes = MouseEncoder.encode(event, modes: modes) else {
            return
        }
        send(bytes, scrollsToBottom: false)
    }

    /// The screen cell under `point` (view coordinates), clamped to the grid.
    func gridCell(at point: CGPoint) -> TerminalCursorPosition {
        let metrics = renderer.metrics
        let rowCount = max(drawnRows.count, 1)
        let columns = max(drawnRows.first?.row.columns ?? 1, 1)
        let row = min(max(Int((point.y / metrics.cellHeight).rounded(.down)), 0), rowCount - 1)
        let column = min(max(Int((point.x / metrics.cellWidth).rounded(.down)), 0), columns - 1)
        return TerminalCursorPosition(row: row, column: column)
    }
}
