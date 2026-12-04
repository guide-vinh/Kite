import Foundation

/// Durations of the SPLIT checks (`SP.*`).
public extension Timing {
    /// How long the dragged tab hovers over the right edge before its release, so the drop highlight shows; the
    /// window is captured at the end of it.
    static let splitEdgeHover: Duration = .milliseconds(500)
    /// The wait for the panes to show a change (a key, a drop, a relaunch's restore).
    static let splitPaneWait: Duration = .seconds(5)
}
