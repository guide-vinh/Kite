import AppKit
import TerminalCore

/// The view's mouse state between events (brief T11 B). Main-thread only (held by `TerminalGridView`).
struct TerminalMouseState {
    /// What the pressed button is doing, decided on the press and kept until its release.
    var gesture: TerminalMouseGesture?
    /// A plain press on a found image or folder path while selecting (IMAGECLICK, FOLDERLINK): the path opens on a
    /// release over the pressed cell with nothing selected; a drag off the cell drops it.
    var pathClick: (target: TerminalLinkTarget, pressed: TerminalTextPosition)?
    /// A ⌘-press on a folder path whose check had not finished yet (FOLDERLINK): the press went on as without the
    /// link layer, and the folder is looked up and opened on a release over the pressed cell with nothing selected.
    var commandFolderClick: (folder: TerminalImagePath, pressed: TerminalTextPosition)?
    /// A plainly clicked folder waiting for the double-click time before Finder comes to the front; the next press
    /// cancels it. `keptCell` is the press a program that reports the mouse was not given (`+FolderClick`).
    var waitingFolder: (task: Task<Void, Never>, keptCell: TerminalCursorPosition?)?
    /// How long that wait is: the user's double-click speed (tests shorten it).
    var folderOpenDelay: @MainActor () -> Duration = { .seconds(NSEvent.doubleClickInterval) }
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
