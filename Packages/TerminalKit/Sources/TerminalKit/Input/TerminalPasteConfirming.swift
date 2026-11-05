import AppKit

/// Asks the user before a paste the terminal should not send blindly (brief T11 B, TE-IN-11, DECISIONS 2026-11-04
/// Q11). Injected into `TerminalGridView` (production: `AlertPasteConfirmer`; tests: a fake). App hook: T10 may pass
/// its own.
@MainActor
protocol TerminalPasteConfirming {
    /// True when the user agrees to paste text of `lineCount` lines while bracketed paste is off.
    func confirmPaste(lineCount: Int, for view: NSView) async -> Bool
    /// Tells the user a paste of `byteCount` encoded bytes was refused because it is over `limit` bytes.
    func reportPasteTooLarge(byteCount: Int, limit: Int, for view: NSView) async
}
