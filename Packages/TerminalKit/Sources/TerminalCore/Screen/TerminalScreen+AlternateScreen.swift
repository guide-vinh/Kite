import Foundation

/// Normal and alternate screens with xterm's 47 / 1047 / 1049 semantics (TE-SCR-08, xterm `ctlseqs`). The cursor,
/// modes, charsets, scroll region and tab stops are shared; each screen has its own rows and its own DECSC slot.
extension TerminalScreen {
    /// `?47`: shows the alternate (`true`) or normal screen without clearing either. Switching to the screen already
    /// shown does nothing; a switch sets `needsFullRedraw`.
    mutating func switchScreen(toAlternate: Bool) {
        guard toAlternate != isAlternateScreenActive else {
            return
        }
        closeAgentTurn() // The alternate screen takes no turn (G7).
        swap(&grid, &inactiveGrid)
        swap(&savedCursor, &inactiveSavedCursor)
        isAlternateScreenActive = toAlternate
        needsFullRedraw = true
    }

    /// `?1047`: set switches to the alternate screen; reset clears the alternate screen, then shows the normal one.
    /// Reset while the normal screen is shown does nothing.
    mutating func setAlternateScreenClearMode(_ isSet: Bool) {
        if isSet {
            switchScreen(toAlternate: true)
        } else if isAlternateScreenActive {
            clearScreen()
            switchScreen(toAlternate: false)
        }
    }

    /// `?1049`: set saves the cursor (DECSC, normal screen's slot), switches to the alternate screen and clears it;
    /// reset shows the normal screen and restores its cursor (DECRC). Either does nothing when its screen is already
    /// shown.
    mutating func setAlternateScreenSaveCursorMode(_ isSet: Bool) {
        guard isSet != isAlternateScreenActive else {
            return
        }
        if isSet {
            saveCursor()
            switchScreen(toAlternate: true)
            clearScreen()
        } else {
            switchScreen(toAlternate: false)
            restoreCursor()
        }
    }

    /// Erases the screen being shown as ED 2 does (the cursor stays).
    private mutating func clearScreen() {
        // ED 2 is always a known selector, so the result is always true.
        _ = eraseInDisplay(EraseExtent.all.rawValue)
    }
}
