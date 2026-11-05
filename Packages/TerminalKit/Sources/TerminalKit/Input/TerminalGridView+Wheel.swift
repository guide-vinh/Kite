import AppKit
import TerminalCore

/// Wheel and trackpad scrolling (brief T11 B, TE-IN-07/08): deltas become whole lines (`TerminalWheelAccumulator`),
/// then go where `TerminalMouseRouter.wheelRoute` says: wheel reports (one per line, capped per event), alternate
/// scroll arrows, or the scrollback viewport. Horizontal deltas are used only for reports.
extension TerminalGridView {
    override func scrollWheel(with event: NSEvent) {
        scrollWheel(TerminalWheelInput(event: event), at: convert(event.locationInWindow, from: nil))
    }

    func scrollWheel(_ input: TerminalWheelInput, at point: CGPoint) {
        if input.beginsGesture {
            mouse.verticalWheel.reset()
            mouse.horizontalWheel.reset()
        }
        let metrics = renderer.metrics
        let lines = mouse.verticalWheel.lines(
            for: input.deltaY, isPrecise: input.isPrecise, cellSize: metrics.cellHeight
        )
        let modes = engine.modes
        let route = TerminalMouseRouter.wheelRoute(
            modes: modes,
            isAlternateScreen: viewport.lines.isAlternateScreen,
            shiftHeld: input.modifiers.contains(.shift),
            isAtBottom: viewport.isAtBottom
        )
        switch route {
        case .report:
            let columns = mouse.horizontalWheel.lines(
                for: input.deltaX, isPrecise: input.isPrecise, cellSize: metrics.cellWidth
            )
            reportWheel(lines: lines, columns: columns, at: gridCell(at: point), input: input, modes: modes)
        case .alternateScroll:
            send(AlternateScroll.encode(lines: lines, modes: modes), scrollsToBottom: false)
        case .viewport:
            scrollViewport(by: lines)
        case .none:
            break
        }
    }

    /// One wheel report per line (up for positive `lines`, left for positive `columns`), at most
    /// `TerminalMouseConstants.maxWheelReportsPerEvent` in all.
    private func reportWheel(
        lines: Int, columns: Int, at cell: TerminalCursorPosition, input: TerminalWheelInput, modes: TerminalModes
    ) {
        let vertical = lines > 0 ? MouseButton.wheelUp : .wheelDown
        let horizontal = columns > 0 ? MouseButton.wheelLeft : .wheelRight
        let buttons = Array(repeating: vertical, count: Int(lines.magnitude))
            + Array(repeating: horizontal, count: Int(columns.magnitude))
        var bytes: [UInt8] = []
        for button in buttons.prefix(TerminalMouseConstants.maxWheelReportsPerEvent) {
            let event = MouseEvent(
                kind: .wheel, button: button, column: cell.column, row: cell.row, modifiers: input.modifiers
            )
            bytes += MouseEncoder.encode(event, modes: modes) ?? []
        }
        send(bytes, scrollsToBottom: false)
    }
}
