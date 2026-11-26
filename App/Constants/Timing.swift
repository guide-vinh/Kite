import Foundation

/// Every duration and debounce interval used by the app.
enum Timing {
    /// Idle time after the last divider move before pane sizes are written to settings.
    static let layoutSaveDebounce: Duration = .milliseconds(500)
    /// Debounce of file system events before the tree and the git panel refresh. Short enough that a change is
    /// visible in both well within a second (FSEvents latency + this + one listing + one `git status`).
    static let fileEventDebounce: Duration = .milliseconds(200)
    /// The longest opening a project may hold the main thread (NFR-PERF-09, LC6), even while the file watcher's start
    /// waits on the kernel for seconds: below the 250 ms at which macOS reports an app hang.
    static let projectOpenMainThreadBudget: Duration = .milliseconds(100)
    /// Idle time after the last change of the Find in Files query or options before the search runs: one `git grep`
    /// per pause in typing, not per keystroke. Short, so the results follow a pause quickly (UX1-19); "Searching…"
    /// shows from the keystroke on.
    static let findInFilesDebounce: Duration = .milliseconds(150)
    /// Search Everywhere's double-⇧ (`DoubleShiftDetector`): each Shift tap must be shorter than this, and the second
    /// tap must start within this after the first one ended. IntelliJ's double-modifier window is about as long; a
    /// Shift held for a capital letter takes longer.
    static let doubleShiftInterval: Duration = .milliseconds(400)

    /// How long a git action may run before the UI shows that it is running (git spec §2, §3): the branch popup's
    /// loading rows and the switch's progress card.
    static let gitProgressDelay: Duration = .milliseconds(400)

    /// The longest a terminal shell's folder read (libproc, when tabs are remembered) may take before the tab keeps
    /// its last known folder. The call answers in microseconds; this only bounds a stalled read.
    static let terminalFolderReadTimeout: Duration = .milliseconds(250)

    /// The commit success toast (git spec §8): fade in, hold, fade out.
    static let commitToastFadeIn: TimeInterval = 0.16
    static let commitToast: Duration = .seconds(4)
    static let commitToastFadeOut: TimeInterval = 0.3
    /// One turn of the spinner on the commit button.
    static let commitSpinnerTurn: TimeInterval = 0.9

    /// A terminal tab's bell flash: rising to its peak, then fading back (`TerminalBellFlashOverlay`). Together
    /// shorter than `TerminalBellState.minimumInterval`, so a stream of bells never animates continuously.
    static let terminalBellFlashRise: TimeInterval = 0.08
    static let terminalBellFlashFall: TimeInterval = 0.32

    /// One slide of the indeterminate progress bar along its track.
    static let gitProgressSlide: TimeInterval = 0.9

    // MARK: Motion (Floating Glass spec §8; curves in `Motion`)

    /// Hover in (a terminal tab's close button appearing).
    static let hoverIn: TimeInterval = 0.12
    /// Hover out (the close button fading away).
    static let hoverOut: TimeInterval = 0.15
    /// A floating panel's shadow moving between its resting and focused elevation (Floating Glass spec §8; instant with
    /// Reduce Motion).
    static let panelFocus: TimeInterval = 0.15
    /// The raised chip moving to the newly selected editor tab or terminal pill (`matchedGeometryEffect`, easeOut).
    static let chipMove: TimeInterval = 0.18
    /// With Reduce Motion: the cross-fade that replaces a move or a scale (the chip, the popups).
    static let crossFade: TimeInterval = 0.12
    /// A chip sinking while pressed (easeOut; instant with Reduce Motion).
    static let chipPress: TimeInterval = 0.08
    /// A popup (Search Everywhere, Find in Files) appearing: scale 0.98 → 1 and fade, and its scrim fading in
    /// (easeOut; `crossFade` with Reduce Motion). Read by the popups (piece E).
    static let popupAppear: TimeInterval = 0.16
    /// A popup fading away (easeIn, also with Reduce Motion). Read by the popups (piece E).
    static let popupDismiss: TimeInterval = 0.12
    /// The rail expanding or collapsing (52 ↔ 212): a spring with this response… (instant with Reduce Motion).
    static let railExpandSpringResponse: Double = 0.3
    /// …and this damping fraction.
    static let railExpandSpringDamping: Double = 0.9
}
