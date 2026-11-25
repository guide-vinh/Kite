import Foundation

/// Counts and sizes of the LC2 AI-session checks (L2.ai.*).
public extension Limits {
    /// The longest `#!` line macOS runs is 512 bytes; the interpreter path stays well below.
    static let stubShebangMaxLength = 400
    /// A stub session name: a short word.
    static let stubNameMaxLength = 24
    /// `PROC_PIDPATHINFO_MAXSIZE` (4 × `MAXPATHLEN`): the buffer `proc_pidpath` fills.
    static let processPathBufferSize = 4 * 1024
    /// L2.ai.rows: opens of the panel while waiting for the expected states (each open recomputes the snapshot; the
    /// app only refreshes rule 5, output recency, on its 60 s tick while the panel stays open).
    static let menuBarPanelOpens = 3
}
