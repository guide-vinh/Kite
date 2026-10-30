import Darwin

/// Buffer sizes for reading process information with libproc (CLAUDE.md §4: no inline magic numbers).
enum ForegroundProcessLimits {
    /// `PROC_PIDPATHINFO_MAXSIZE` (4 × `MAXPATHLEN`), the size `proc_pidpath` requires.
    static let pathBufferSize = 4 * Int(MAXPATHLEN)
    /// Room for the kernel's short process name (`2 × MAXCOMLEN` plus the terminator).
    static let nameBufferSize = 2 * Int(MAXCOMLEN) + 1
    /// Extra pid slots beyond the counted group size, for processes that join the group between the two calls.
    static let extraProcessSlots = 8
}
