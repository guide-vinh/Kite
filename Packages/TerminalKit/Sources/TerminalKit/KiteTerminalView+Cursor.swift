import AppKit
import CoreKit
import SwiftTerm

/// The cursor on the SwiftTerm engine (brief 50 W3, FR-TERM-31/32):
/// - the user's shape and blink (`apply(cursor:)`) show until the program sends DECSCUSR 1–6; DECSCUSR 0 and RIS go
///   back to the user's cursor (`TerminalCursorStyleScanner`), where SwiftTerm alone would show a blinking block;
/// - Reduce Motion shows every style steady and follows the setting's changes live;
/// - without focus (the view not first responder, or its window not key) SwiftTerm itself draws the cell's outline
///   for every shape and stops the blink (`CaretView`, `caretViewTracksFocus`, on by default).
/// SwiftTerm keeps its own blink animation (a 0.7 s fade it does not expose), so `TerminalKitTiming` does not apply.
extension KiteTerminalView {
    /// The user's cursor from Settings. A program's own style stays until it resets.
    func apply(cursor setting: TerminalCursorSetting) {
        cursorSetting = setting
        if programCursorStyle == nil {
            getTerminal().setCursorStyle(TerminalCursorStyleMapping.swiftTermStyle(setting))
        }
    }

    /// After SwiftTerm parsed a chunk with a cursor-style sequence: remembers a program's style, or returns to the
    /// user's on DECSCUSR 0 and RIS. Other numbers SwiftTerm ignores, and so does this.
    func noteProgramCursorStyle(_ event: TerminalCursorStyleScanner.Event) {
        switch event {
        case let .setStyle(number):
            if let style = TerminalCursorStyleMapping.swiftTermStyle(decscusr: number) {
                programCursorStyle = style
            } else if number == 0 {
                returnToSettingCursor()
            }
        case .reset:
            returnToSettingCursor()
        }
    }

    /// The style SwiftTerm draws for `style`: its steady form while Reduce Motion is on.
    func displayedCursorStyle(_ style: CursorStyle) -> CursorStyle {
        reduceMotion() ? TerminalCursorStyleMapping.steady(style) : style
    }

    /// Re-reads Reduce Motion whenever the display options change.
    func observeReduceMotion(_ center: NotificationCenter) {
        center.addObserver(
            self,
            selector: #selector(accessibilityDisplayOptionsDidChange(_:)),
            name: NSWorkspace.accessibilityDisplayOptionsDidChangeNotification,
            object: nil
        )
    }

    @objc private func accessibilityDisplayOptionsDidChange(_: Notification) {
        let terminal = getTerminal()
        cursorStyleChanged(source: terminal, newStyle: terminal.options.cursorStyle)
    }

    private func returnToSettingCursor() {
        programCursorStyle = nil
        let style = TerminalCursorStyleMapping.swiftTermStyle(cursorSetting)
        let terminal = getTerminal()
        if terminal.options.cursorStyle == style {
            // SwiftTerm already set its own default (a blinking block); no change to announce, but redraw anyway.
            cursorStyleChanged(source: terminal, newStyle: style)
        } else {
            terminal.setCursorStyle(style)
        }
    }
}
