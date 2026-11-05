/// Sizes and counts of the PTY session layer (CLAUDE.md §4: no inline magic numbers).
enum PTYLimits {
    /// Bytes read from the master per `read` (ADR 0031 D2). One reused buffer per session: large enough that a fast
    /// producer (`cat` of a big file) needs few system calls, small enough that one delivery to the engine stays
    /// short, so backpressure reacts quickly.
    static let readChunk = 64 * 1024
    /// Most input bytes that may wait for the program (TE-PTY-09, ADR 0031 D2). A program that does not read its
    /// input (e.g. `sleep`) must not make Kite buffer an unbounded paste; 1 MiB holds any realistic paste.
    static let maxPendingInput = 1024 * 1024
    /// Opens of a PTY master tried before giving up: the first, plus one retry when it reports `EAGAIN`
    /// (ADR 0031 D2 update: SwiftTerm's `forkpty` runs outside `kite_pty_open_master`'s lock, so the kernel race can
    /// still surface once as `EAGAIN` while both engines exist).
    static let masterOpenAttempts = 2
}
