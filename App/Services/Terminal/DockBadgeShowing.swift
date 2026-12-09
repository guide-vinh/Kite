/// The Dock icon's badge (step 50 W4). Keeps AppKit out of `TerminalAttentionCenter`.
@MainActor
protocol DockBadgeShowing: AnyObject {
    /// Shows `count` on the Dock icon; 0 removes the badge.
    func show(count: Int)
}
