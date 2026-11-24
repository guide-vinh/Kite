/// Drives a `TerminalResizeCoalescing` for one session on the main actor: sends at once or schedules the one trailing
/// send, and calls `send` with each grid that should reach the PTY. Both engines use it (brief 50-peer-x2b, A4); the
/// emulator's own reflow is not delayed, only the PTY's window size (`TIOCSWINSZ`, so SIGWINCH).
@MainActor
final class TerminalResizeThrottle {
    /// Runs `action` on the main actor after `delay`. Timers are not cancelled: a stale one finds nothing to do.
    typealias Scheduler = @MainActor (_ delay: Duration, _ action: @escaping @MainActor @Sendable () -> Void) -> Void

    /// One `Task` per trailing send.
    static let taskScheduler: Scheduler = { delay, action in
        Task { @MainActor in
            do {
                try await Task.sleep(for: delay)
            } catch {
                return // The task is never cancelled; nothing should run if it ever is.
            }
            action()
        }
    }

    /// Called with each grid to apply to the PTY. Set by the session right after creating the throttle.
    var send: (@MainActor (TerminalResizeGrid) -> Void)?

    private var coalescing: TerminalResizeCoalescing
    private let now: @MainActor () -> ContinuousClock.Instant
    private let schedule: Scheduler

    init(
        interval: Duration = TerminalKitTiming.resizeCoalesceInterval,
        now: @escaping @MainActor () -> ContinuousClock.Instant = { ContinuousClock.now },
        schedule: @escaping Scheduler = taskScheduler
    ) {
        coalescing = TerminalResizeCoalescing(interval: interval)
        self.now = now
        self.schedule = schedule
    }

    /// A trailing send is waiting. Read by tests.
    var hasPendingSend: Bool {
        coalescing.isTrailingScheduled
    }

    /// The grid changed: sent now, folded into the trailing send, or dropped as unchanged.
    func submit(_ grid: TerminalResizeGrid) {
        switch coalescing.submit(grid, now: now()) {
        case let .sendNow(grid):
            send?(grid)
        case let .scheduleTrailing(after: delay, generation: generation):
            schedule(delay) { [weak self] in
                self?.trailingDidFire(generation: generation)
            }
        case .none:
            break
        }
    }

    /// A discrete change (a zoom step): sent at once unless unchanged; a pending trailing send is dropped.
    func sendNow(_ grid: TerminalResizeGrid) {
        guard let grid = coalescing.sendNow(grid, now: now()) else {
            return
        }
        send?(grid)
    }

    /// The PTY already has `grid` (the spawn's size, or a send made past the throttle); the next change goes out at
    /// once.
    func noteSent(_ grid: TerminalResizeGrid) {
        coalescing.noteSent(grid)
    }

    /// The session exited or is closing: a pending trailing send is dropped, so no ioctl reaches a closed PTY.
    func close() {
        coalescing.close()
    }

    private func trailingDidFire(generation: Int) {
        guard let grid = coalescing.trailingDidFire(generation: generation, now: now()) else {
            return
        }
        send?(grid)
    }
}
