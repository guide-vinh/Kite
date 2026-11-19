import Foundation
import TerminalCore

/// What the view keeps between selection checks (brief KE-A fix round 1, `TerminalGridView+SelectionKeeping`).
/// Main-thread only (held by `TerminalGridView`); reset whenever the selection changes.
struct TerminalSelectionKeepingState {
    /// The snapshot was read while synchronized output (2026) was set, so from a half-drawn screen: it is taken again
    /// from the next published frame without 2026 instead of being compared.
    var isSnapshotStale = false
    /// A frame or check came while 2026 was set: the next check without 2026 reads every on-screen selected line.
    var isFullCheckOwed = false
    /// A frame owed to that check cleared the scrollback.
    var owedScrollbackCleared = false
    /// When a check first found other text; the selection is cleared only when a check at least
    /// `TerminalKitTiming.selectionOutputCheckDelay` later still finds it. Nil when no clear is pending.
    var clearPendingSince: ContinuousClock.Instant?
    /// The release of a selecting press found other text: copy on select runs if a later check keeps the selection.
    var copiesWhenKept = false
    /// Fires the check when no frame comes before the delay ends; exists only while a clear is pending.
    var checkTimer: Timer?

    /// Forgets everything (a new or no selection) and stops the timer.
    mutating func reset() {
        checkTimer?.invalidate()
        self = TerminalSelectionKeepingState()
    }
}
