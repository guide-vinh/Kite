import CoreGraphics
import Foundation

/// Counts and sizes of the terminal, window and project checks (values the app's `Layout` defines are copied with
/// their source named; the copy runs at the default "Medium" text size).
public extension Limits {
    /// Pixel rounding allowed in every frame comparison (points).
    static let terminalFrameTolerance: CGFloat = 1.5
    /// Q: terminal tabs before the window is narrowed.
    static let overflowTabCount = 7
    /// Q: wheel lines of one scroll of the strip.
    static let stripScrollLines: Int32 = -3
    /// G, H: how many times "git push" is typed.
    static let gitPushRepeats = 10
    /// B: room under the one row beyond the room above its text (the row's hairline and the box edge).
    static let keymapBoxSlack: CGFloat = 4
    /// 42.7: the old fixed maximum of the terminal panel (step 42 report: "passes the old 600 pt").
    static let oldBottomPanelMaximum: CGFloat = 600
    /// 42.7: `Layout.mainAreaMinHeight(at: .medium)` = 40 + 24 + 32 + 32 + 16.
    static let mainAreaMinHeightMedium: CGFloat = 144
    /// 42.7: how far above its minimum the main area may stop (the panels' gutters around the editor panel).
    static let mainAreaStopSlack: CGFloat = 16
    /// N: the maximized terminal covers at least this part of the window.
    static let maximizedCoverage: CGFloat = 0.8
    /// P: `Layout.terminalDefaultFontSize`.
    static let terminalDefaultFontSize = 12.5
    /// P: View > Bigger presses in the terminal (then Smaller as many times).
    static let terminalZoomSteps = 2
    /// Q: a width far below any window minimum: the copy clamps it to its own minimum.
    static let narrowestRequestWidth: CGFloat = 1
    /// 42.7: `leftMouseDragged` events between the press on the divider and the release, when its `AXValue` is
    /// refused.
    static let dividerDragSteps = 12
    /// ROWL: ⇧⌘G sent to the open panel at most this many times before the Go to field counts as not found.
    static let goToSends = 3
    /// HARNESS2: room for processes started between counting and listing them (`OpenPanelServiceLocator`).
    static let processListSlack = 64
    /// `proc_pidpath` wants a buffer of `PROC_PIDPATHINFO_MAXSIZE` (4 × `MAXPATHLEN`).
    static let pidPathBufferFactor = 4
}
