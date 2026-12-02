import AppKit
import SwiftTerm

/// `TerminalInputBehavior` on the SwiftTerm view (vendor code untouched): Shift-Return as a new line and copy on
/// select. Typed and copied text is never logged.
extension KiteTerminalView {
    /// Shift-Return with the setting on, no composition under way and no kitty keyboard flags pushed by the program:
    /// a new line goes out through SwiftTerm's own input path (`send`), as a typed key does: ⌃J while Codex has the
    /// foreground (`foregroundAgent`, CODEXNL), else ESC CR. Otherwise `false`, and
    /// SwiftTerm handles the key: a plain CR, or with flags pushed its kitty encoding `CSI 13 ; 2 u`, which a
    /// kitty-aware TUI (Codex) reads as Shift+Enter (step 50 A1, FR-TERM-33). A program cannot set the flags through
    /// its output (`TerminalKittyKeyboardFilter`, x1a2), so in the app this guard only matters if they are set some
    /// other way.
    func sendsShiftReturnNewline(for events: [NSEvent]) -> Bool {
        guard events.count == 1, let event = events.first, !hasMarkedText(), TerminalShiftReturn.matches(event),
              getTerminal().keyboardEnhancementFlags.isEmpty, inputBehavior().shiftReturnSendsNewline
        else {
            return false
        }
        send(TerminalShiftReturn.newlineBytes(for: foregroundAgent()))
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
