import CoreGraphics

/// Which sidebar widths the workspace's `sidebar | main area` split allows (UX2-01): the terminal below the main area
/// is the main surface, so the sidebar gives way first. It may take only what leaves the main area
/// `mainPreferred` wide (80 terminal columns at the default font), never more than its maximum, and never less than
/// its own minimum: below that, the window is narrower than the rule can serve, and the main area takes what is left
/// (`Layout.windowMinWidth` keeps it above `Layout.mainAreaMinWidth`).
struct SidebarWidthRule: Equatable {
    /// The sidebar's minimum at the current text size (`Layout.sidebarMinimumWidth(at:)`).
    var minimum: CGFloat
    /// The sidebar's maximum (`Layout.sidebarMaxWidth`).
    var maximum: CGFloat
    /// The main area width the sidebar gives way to (`Layout.mainAreaTerminalWidth`).
    var mainPreferred: CGFloat

    /// The allowed sidebar widths when the split view has `available` points for the sidebar and the main area.
    func range(available: CGFloat) -> ClosedRange<CGFloat> {
        let upper = min(maximum, available - mainPreferred)
        return minimum ... max(minimum, upper)
    }

    /// The width the sidebar is laid out at for the stored (user's) width: the stored width within `range`.
    func width(stored: CGFloat, available: CGFloat) -> CGFloat {
        let allowed = range(available: available)
        return min(max(stored, allowed.lowerBound), allowed.upperBound)
    }
}
