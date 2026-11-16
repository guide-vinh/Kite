/// Sizes and counts of the PTY session layer (CLAUDE.md §4: no inline magic numbers).
enum PTYLimits {
    /// Bytes read from the master per `read` (ADR 0031 D2). One reused buffer per session: large enough that a fast
    /// producer (`cat` of a big file) needs few system calls, small enough that one delivery to the engine stays
    /// short, so backpressure reacts quickly.
    static let readChunk = 64 * 1024
    /// Most output bytes parsed in one hold of the engine lock (ADR 0031 D2): a 64 KiB read is parsed in 4 holds,
    /// and the view, which takes the lock ahead of a waiting feeder, waits for one hold at most. Plain output parses
    /// at over 150 MB/s (T17), so 16 KiB holds the lock for about 0.1 ms; amplifying sequences are bounded by
    /// `TerminalLimits.maxFeedWork` as well.
    static let parseSlice = 16 * 1024
    /// Most input bytes that may wait for the program (TE-PTY-09, ADR 0031 D2). A program that does not read its
    /// input (e.g. `sleep`) must not make Kite buffer an unbounded paste. 16 MiB (step 50 A13; was 1 MiB): twice
    /// `TerminalLimits.maxPasteBytes`, so a paste at the cap is accepted whole even behind earlier input. The FIFO
    /// holds bytes only while the program does not read them, so the memory is spent only in that case.
    static let maxPendingInput = 16 * 1024 * 1024
    /// Opens of a PTY master tried before giving up: the first, plus one retry when it reports `EAGAIN`
    /// (ADR 0031 D2 update: SwiftTerm's `forkpty` runs outside `kite_pty_open_master`'s lock, so the kernel race can
    /// still surface once as `EAGAIN` while both engines exist).
    static let masterOpenAttempts = 2
}
