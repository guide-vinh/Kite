import Foundation

/// Durations of the step 43 checks (43.1–43.9); no T43 file waits with a literal.
public extension Timing {
    /// A shell's title (its prompt hook or an OSC 2 sequence) reaches the pill's tooltip.
    static let t43TitleWait: Duration = .seconds(8)
    /// The `sleep` argument that keeps an OSC 2 title from the next prompt's hook while it is read; ended by ⌃C.
    static let t43TitleHoldArgument = "30"
    /// The rename field appears after a double-click, an action or a menu item, or goes after Return / Escape.
    static let t43FieldWait: Duration = .seconds(5)
    /// `exit` in a tab until its Restart button shows, and Restart until a shell answers again.
    static let t43RestartWait: Duration = .seconds(10)
    /// The SwiftTerm engine shows no AX text: after `claude` runs under the copy, the time it gets to draw before the
    /// screenshot.
    static let t43ClaudeDrawSettle: Duration = .seconds(5)
    /// The watcher banner appears (or not) after opening the unwatchable project.
    static let t43BannerWait: Duration = .seconds(10)
    /// After Retry, until the banner goes and the file made meanwhile shows in the tree.
    static let t43RetryWait: Duration = .seconds(10)
    /// Restored tabs show after a relaunch (one per tab, each starting a shell).
    static let t43RestoreWait: Duration = .seconds(20)
    /// A git status change (the fixture's edited file) reaches the rail tile.
    static let t43DirtyWait: Duration = .seconds(10)
}
