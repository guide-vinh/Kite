/// Folds a burst of grid changes into a few PTY window-size changes (brief 50-peer-x2b, A4): a live window resize, a
/// sidebar toggle or a maximize animation changes the grid once per frame, and each `TIOCSWINSZ` sends the program a
/// SIGWINCH, so Ink (Claude Code) and ratatui (Codex) would redraw once per frame. Pure: the caller passes the time
/// and schedules the trailing send (`TerminalResizeThrottle`).
///
/// - The first change after a quiet `interval` is sent at once (leading edge).
/// - A change within `interval` of the last send schedules one trailing send at `lastSend + interval`; later changes
///   until it fires replace its grid, so the **last grid is always sent** and sends are at least `interval` apart.
/// - A grid equal to the last one sent is not sent again (also at the trailing edge: a burst that ends where it began
///   sends nothing more).
/// - `sendNow` sends a discrete change (a zoom step, one per key press) at once: it is not a frame of an animation.
/// - `noteSent` records a grid the PTY already has (the spawn's size) without opening a burst, so the next change
///   still goes out at once. After `close()` nothing is sent any more: a pending trailing send is dropped.
struct TerminalResizeCoalescing: Equatable, Sendable {
    let interval: Duration
    /// The grid the PTY has, as far as this coalescer sent or was told.
    private(set) var lastSent: TerminalResizeGrid?
    /// When the last send was made; `nil` before the first one and after `noteSent`.
    private(set) var lastSendTime: ContinuousClock.Instant?
    /// The grid the scheduled trailing send will carry.
    private(set) var pending: TerminalResizeGrid?
    /// A trailing send is scheduled and has not fired yet.
    private(set) var isTrailingScheduled = false
    /// The session ended: nothing is sent any more.
    private(set) var isClosed = false
    /// Which scheduled trailing send is the current one; `noteSent` and `close()` make an earlier one stale.
    private(set) var generation = 0

    init(interval: Duration = TerminalKitTiming.resizeCoalesceInterval) {
        self.interval = interval
    }

    /// The grid changed to `grid` at `now`.
    mutating func submit(_ grid: TerminalResizeGrid, now: ContinuousClock.Instant) -> TerminalResizeDecision {
        guard !isClosed else {
            return .none
        }
        if isTrailingScheduled {
            pending = grid
            return .none
        }
        guard grid != lastSent else {
            return .none
        }
        if let lastSendTime, now - lastSendTime < interval {
            pending = grid
            isTrailingScheduled = true
            generation += 1
            return .scheduleTrailing(after: interval - (now - lastSendTime), generation: generation)
        }
        lastSent = grid
        lastSendTime = now
        return .sendNow(grid)
    }

    /// The trailing send scheduled as `generation` fires at `now`: the grid to send, or `nil` when there is nothing
    /// new to send.
    mutating func trailingDidFire(generation: Int, now: ContinuousClock.Instant) -> TerminalResizeGrid? {
        guard isTrailingScheduled, generation == self.generation else {
            return nil // A stale timer: `close()` or `noteSent` already settled it.
        }
        isTrailingScheduled = false
        defer { pending = nil }
        guard !isClosed, let pending, pending != lastSent else {
            return nil
        }
        lastSent = pending
        lastSendTime = now
        return pending
    }

    /// A discrete change (a zoom step) at `now`: the grid to send at once, past the interval, or `nil` when it is the
    /// grid already sent or the session ended. A pending trailing send is dropped: `grid` is the newer size.
    mutating func sendNow(_ grid: TerminalResizeGrid, now: ContinuousClock.Instant) -> TerminalResizeGrid? {
        guard !isClosed else {
            return nil
        }
        if isTrailingScheduled {
            pending = nil
            isTrailingScheduled = false
            generation += 1
        }
        guard grid != lastSent else {
            return nil
        }
        lastSent = grid
        lastSendTime = now
        return grid
    }

    /// The PTY already has `grid` (set at the spawn, or sent past the coalescer). A pending trailing send is dropped:
    /// `grid` is the newer size. The next change is sent at once.
    mutating func noteSent(_ grid: TerminalResizeGrid) {
        lastSent = grid
        lastSendTime = nil
        pending = nil
        isTrailingScheduled = false
        generation += 1
    }

    /// The session exited or closed: a pending trailing send is dropped, and nothing is sent from now on.
    mutating func close() {
        isClosed = true
        pending = nil
        isTrailingScheduled = false
        generation += 1
    }
}
