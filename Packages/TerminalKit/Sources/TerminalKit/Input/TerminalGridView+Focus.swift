import AppKit
import TerminalCore

/// Focus reports (TE-IN-13): the view is focused while it is its window's first responder and the window is key.
/// Each change sends `CSI I` / `CSI O` when the program set mode 1004; the same state is never sent twice in a row.
/// Hooks: becoming/resigning first responder and the window key-state observer (`updateWindowKeyState`).
extension TerminalGridView {
    override func becomeFirstResponder() -> Bool {
        let accepted = super.becomeFirstResponder()
        IMEDiag.log("becomeFirstResponder \(accepted)")
        if accepted {
            updateFocus(isFirstResponder: true)
        }
        return accepted
    }

    override func resignFirstResponder() -> Bool {
        let accepted = super.resignFirstResponder()
        IMEDiag.log("resignFirstResponder \(accepted)")
        if accepted {
            updateFocus(isFirstResponder: false)
        }
        return accepted
    }

    /// Recomputes focus and reports a change. `isFirstResponder` is given while AppKit is still switching
    /// responders (the window's `firstResponder` is updated only after these calls return).
    func updateFocus(isFirstResponder: Bool? = nil) {
        let firstResponder = isFirstResponder ?? (window?.firstResponder === self)
        updateCursorFocus(isFirstResponder: firstResponder)
        let focused = firstResponder && isWindowKey(window)
        guard focused != input.isFocused else {
            return
        }
        input.isFocused = focused
        let report = FocusEncoder.encode(focused: focused, reportingEnabled: engine.modes.focusReporting)
        send(report, scrollsToBottom: false)
    }

    /// The cursor turns hollow and stops blinking when another view takes the keys, and solid again when this one
    /// gets them back (L3; the window's key state is `updateWindowKeyState`'s).
    private func updateCursorFocus(isFirstResponder: Bool) {
        guard blink.isFirstResponder != isFirstResponder else {
            return
        }
        blink.isFirstResponder = isFirstResponder
        restartBlinkTimer()
        invalidateCursorRow()
    }
}
