/// Decides when a session types its startup command at the shell's first prompt. One rule for both engines; the
/// session only reports output and sends the bytes.
///
/// After the shell started, the command is delivered once the shell has printed something and then stayed quiet for
/// `quietInterval`. If that never happens, it is delivered `maximumWait` after the start anyway: the terminal keeps it
/// as typeahead until the shell reads it. It is delivered exactly once and then forgotten, and never after `cancel()`.
/// While held (`hold()`), nothing is delivered; `release(typing:)` delivers a command that came due meanwhile, or
/// forgets it.
@MainActor
final class TerminalStartupCommandGate {
    /// Runs `action` on the main actor after `delay`. Timers are not cancelled: a stale one finds nothing to do.
    typealias Scheduler = @MainActor (_ delay: Duration, _ action: @escaping @MainActor @Sendable () -> Void) -> Void

    /// One `Task` per timer.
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

    /// Called once with the bytes to write. Set by the session right after creating the gate.
    var onDeliver: (@MainActor ([UInt8]) -> Void)?

    /// The command's bytes and Return; `nil` once delivered or cancelled, or when there is no command.
    private var pendingBytes: [UInt8]?
    private let quietInterval: Duration
    private let maximumWait: Duration
    private let schedule: Scheduler
    private var hasStarted = false
    private var hasOutput = false
    /// Which quiet timer is the current one; each new output makes the earlier timers stale.
    private var quietTimerGeneration = 0
    /// `hold()` is in effect.
    private var isHeld = false
    /// A timer fired during the hold: the command is typed as soon as it is released.
    private var isDue = false

    /// Whether a command is still waiting to be delivered.
    var isPending: Bool {
        pendingBytes != nil
    }

    init(
        command: String?,
        quietInterval: Duration = TerminalKitTiming.startupCommandQuietInterval,
        maximumWait: Duration = TerminalKitTiming.startupCommandMaximumWait,
        schedule: @escaping Scheduler = taskScheduler
    ) {
        pendingBytes = command.map(Self.bytes)
        self.quietInterval = quietInterval
        self.maximumWait = maximumWait
        self.schedule = schedule
    }

    /// The shell is running and bytes can be written. Output that came earlier counts.
    func shellStarted() {
        guard isPending, !hasStarted else {
            return
        }
        hasStarted = true
        schedule(maximumWait) { [weak self] in
            self?.deliver()
        }
        if hasOutput {
            startQuietTimer()
        }
    }

    /// The shell printed something. Costs nothing once the command is gone.
    func outputReceived() {
        guard isPending else {
            return
        }
        hasOutput = true
        if hasStarted {
            startQuietTimer()
        }
    }

    /// The session ended or is ending, or the user typed first: the command is forgotten and never delivered.
    func cancel() {
        pendingBytes = nil
    }

    private func startQuietTimer() {
        quietTimerGeneration += 1
        let generation = quietTimerGeneration
        schedule(quietInterval) { [weak self] in
            guard let self, generation == quietTimerGeneration else {
                return
            }
            deliver()
        }
    }

    /// Keeps the command from being typed until `release(typing:)` (New AI Session checks its tool meanwhile, UX1-10).
    /// The timers run on: a command that came due while held is typed at the release.
    func hold() {
        guard isPending else {
            return
        }
        isHeld = true
    }

    /// Puts `command` in place of the one still waiting; nothing once it was delivered or cancelled.
    func replace(command: String) {
        if isPending {
            pendingBytes = Self.bytes(of: command)
        }
    }

    /// Ends `hold()`: `typing` types a command that is already due now (else at its usual time); `false` forgets it.
    func release(typing: Bool) {
        guard typing else {
            cancel()
            return
        }
        isHeld = false
        if isDue {
            deliver()
        }
    }

    private static func bytes(of command: String) -> [UInt8] {
        Array(command.utf8) + [TerminalKitDefaults.returnKeyByte]
    }

    private func deliver() {
        guard !isHeld else {
            isDue = isPending
            return
        }
        guard let bytes = pendingBytes else {
            return
        }
        pendingBytes = nil
        onDeliver?(bytes)
    }
}
