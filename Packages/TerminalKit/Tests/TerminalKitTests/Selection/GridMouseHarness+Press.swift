import AppKit
@testable import TerminalKit
import Testing

/// A press, drags and a release as separate steps (brief KE-A), so a test can feed output while the button is down.
extension GridMouseHarness {
    func press(column: Double, row: Double, modifiers: NSEvent.ModifierFlags = []) throws {
        try view.mouseDown(with: mouseEvent(.leftMouseDown, column: column, row: row, modifiers: modifiers))
    }

    func dragTo(column: Double, row: Double, modifiers: NSEvent.ModifierFlags = []) throws {
        try view.mouseDragged(with: mouseEvent(.leftMouseDragged, column: column, row: row, modifiers: modifiers))
    }

    func release(column: Double, row: Double, modifiers: NSEvent.ModifierFlags = []) throws {
        try view.mouseUp(with: mouseEvent(.leftMouseUp, column: column, row: row, modifiers: modifiers))
    }
}
