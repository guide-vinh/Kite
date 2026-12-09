import Foundation

/// Moves between the open project windows (the project rail, ⌥⌘1…9). Keeps AppKit out of the view models.
@MainActor
protocol ProjectWindowSwitching: AnyObject {
    /// Brings the window of `target` forward (deminiaturized, key, in front), at the frame of the window of `source`
    /// unless either is in full screen. Unknown URLs do nothing.
    func bringForward(_ target: URL, matchingFrameOf source: URL)
    /// Asks the window of `url` to close as its close button does, so its close guard asks first (running terminal
    /// jobs, unsaved changes). Unknown URLs do nothing.
    func requestClose(_ url: URL)
}
