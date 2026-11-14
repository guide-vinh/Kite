import AppKit
import SwiftTerm

/// `TerminalInputBehavior` on the SwiftTerm view (vendor code untouched): Shift-Return as a new line and copy on
/// select. Typed and copied text is never logged.
extension KiteTerminalView {
    /// Shift-Return with the setting on and no composition under way: ESC CR goes out through SwiftTerm's own input
    /// path (`send`), as a typed key does. Otherwise `false`, and SwiftTerm handles the key (a plain CR).
    func sendsShiftReturnNewline(for events: [NSEvent]) -> Bool {
        guard events.count == 1, let event = events.first, !hasMarkedText(), TerminalShiftReturn.matches(event),
              inputBehavior().shiftReturnSendsNewline
        else {
            return false
        }
        send(TerminalShiftReturn.newlineBytes)
        return true
    }

    /// The end of a press: with copy on select on, a press that selected text puts it on `selectionPasteboard` the way
    /// SwiftTerm's Copy does (plain string, the pasteboard cleared first).
    func finishSelectionPress() {
        let press = selectionPress
        selectionPress = TerminalSelectionPress()
        guard press.madeSelection, selectionActive, inputBehavior().copiesOnSelect,
              let text = getSelection(), !text.isEmpty
        else {
            return
        }
        selectionPasteboard.clearContents()
        selectionPasteboard.setString(text, forType: .string)
    }
}
