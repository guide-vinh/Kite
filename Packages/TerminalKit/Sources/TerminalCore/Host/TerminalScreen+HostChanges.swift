import Foundation

/// The title and the host changes of a screen (brief T7 round B item 2).
public extension TerminalScreen {
    /// The window title (OSC 0 / 2 or a title-stack pop), sanitized by `OSCTitleSanitizer`; empty when none is set.
    var title: String {
        host.title
    }

    /// Titles saved by `CSI 22 t`, oldest first (at most `TerminalLimits.maxTitleStackDepth`).
    var titleStack: [String] {
        host.titleStack
    }

    /// What changed for the host since the last call (title, working directory, bells, allowed clipboard write);
    /// resets it. `bellCount` here counts since the last take; the screen's own `bellCount` keeps the total.
    mutating func takeHostChanges() -> TerminalHostChanges {
        host.takeChanges()
    }
}
