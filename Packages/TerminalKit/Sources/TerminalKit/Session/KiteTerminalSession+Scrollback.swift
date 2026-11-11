import CoreKit
import Foundation
import TerminalCore

/// Scrollback restore on Kite's own terminal (brief 49 Peer 5, FR-TERM-25).
public extension KiteTerminalSession {
    /// Copies the screen under the engine lock (a copy-on-write value, so the lock is held only to copy it), then
    /// builds the text off the main actor from the copy: scrollback and normal screen, never the alternate screen.
    func scrollbackText(maxLines: Int, maxBytes: Int) async -> String {
        let screen = engine.snapshot()
        return await TerminalPlainTextBuilder.text(of: screen, maxLines: maxLines, maxBytes: maxBytes)
    }
}

extension KiteTerminalSession {
    /// Feeds the restored output (`TerminalConfiguration.restoredScrollback`, sanitized, then the separator line)
    /// straight into the engine, before the shell is spawned: it is not PTY output and not user input, so no reply,
    /// `onUserInput`, bell, title or shell-integration mark can come of it. Once; the bytes are dropped afterwards.
    func feedRestoredScrollback() {
        guard !restoredScrollbackBytes.isEmpty else {
            return
        }
        engine.feed(restoredScrollbackBytes)
        restoredScrollbackBytes = []
        logger.debug("Restored a terminal tab's output")
    }
}
