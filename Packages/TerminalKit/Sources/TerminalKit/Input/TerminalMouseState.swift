import AppKit
import TerminalCore

/// The view's mouse state between events (brief T11 B). Main-thread only (held by `TerminalGridView`).
struct TerminalMouseState {
    /// What the pressed button is doing, decided on the press and kept until its release.
    var gesture: TerminalMouseGesture?
    /// The cell of the last press or motion report: motion is reported once per cell.
    var lastReportedCell: TerminalCursorPosition?
    /// Wheel fractions, vertical and horizontal.
    var verticalWheel = TerminalWheelAccumulator()
    var horizontalWheel = TerminalWheelAccumulator()
    /// The last drag position (view coordinates) while selecting, for auto-scroll.
    var dragPoint: CGPoint?
    /// Runs only while a selection drag is outside the view; nil otherwise (no idle timer).
    var autoScrollTimer: Timer?
}
