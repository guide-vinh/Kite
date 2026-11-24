import Foundation
import TerminalCore

/// Builds a session's restore text off the main actor (brief 49 Peer 5, FR-TERM-25), from what the session copied:
/// Kite's screen value, or the newest SwiftTerm rows.
enum TerminalPlainTextBuilder {
    /// The normal buffer of a copied Kite screen (`TerminalScreen.normalBufferPlainText`).
    @concurrent
    static func text(of screen: TerminalScreen, maxLines: Int, maxBytes: Int) async -> String {
        screen.normalBufferPlainText(maxLines: maxLines, maxBytes: maxBytes)
    }

    /// Physical rows read on the main actor, joined and limited (`TerminalPlainTextExport.text`).
    @concurrent
    static func text(of lines: [TerminalPlainTextLine], maxLines: Int, maxBytes: Int) async -> String {
        TerminalPlainTextExport.text(of: lines, maxLines: maxLines, maxBytes: maxBytes)
    }
}
