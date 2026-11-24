import Foundation

/// Project rail durations (project rail spec §2).
extension Timing {
    /// Interval between two probes of every open project's terminal sessions (the rail's terminal and Claude
    /// badges). One probe is a `proc_pidpath` / `tcgetpgrp` per running session, off the main actor; 2 s keeps a
    /// badge at most two seconds behind a job starting or ending (fine for a glanceable status) with one wake-up every
    /// two seconds while a project is open, instead of a busy loop.
    static let projectRailActivityPollInterval: Duration = .seconds(2)
    /// The active plate and bar fading when the current project changes (none with Reduce Motion).
    static let projectRailSelectionFade: TimeInterval = 0.15
    /// How long the pointer rests on a tile before its hover hint shows (spec §2: 0.5 s). Every hover change restarts
    /// it, so moving across the tiles shows none; the hint goes at once on mouse-down or exit (report R1).
    static let projectRailPopoverDelay: Duration = .milliseconds(500)
    /// Tiles sliding into their new order after a drop (spec §2: 180 ms; none with Reduce Motion).
    static let projectRailReorder: TimeInterval = 0.18
}
