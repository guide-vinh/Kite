import Foundation

/// A main-actor action every `interval` until stopped (the session rows' clock while the menu bar panel or a sessions
/// board is open). Starting again restarts it; stopping when stopped does nothing. Released, it cancels its loop
/// (G3-B):
/// the task lives in a `Sendable` holder that the nonisolated `deinit` can reach, so nothing keeps sleeping after the
/// owner is gone.
@MainActor
final class RepeatingTick {
    /// Waits one interval; throws when the waiting task is cancelled.
    typealias Sleep = @Sendable (Duration) async throws -> Void

    let interval: Duration
    private let sleep: Sleep
    private let holder = RepeatingTickTaskHolder()

    /// - Parameter sleep: the wait between two ticks; `Task.sleep` unless a test drives it by hand.
    init(interval: Duration, sleep: @escaping Sleep = { try await Task.sleep(for: $0) }) {
        self.interval = interval
        self.sleep = sleep
    }

    deinit {
        holder.replace(with: nil)
    }

    var isRunning: Bool {
        holder.isSet
    }

    /// Runs `action` every `interval` from now on (never at once); a running tick is stopped first. Returns the loop's
    /// task, which ends once the tick is stopped or released (tests await it).
    @discardableResult
    func start(_ action: @escaping @MainActor () -> Void) -> Task<Void, Never> {
        let interval = interval
        let sleep = sleep
        let loop = Task { @MainActor in
            while true {
                do {
                    try await sleep(interval)
                } catch {
                    return // Cancelled: stopped or released.
                }
                // stop() can come after the sleep returned but before this task got the main actor back.
                guard !Task.isCancelled else {
                    return
                }
                action()
            }
        }
        holder.replace(with: loop)
        return loop
    }

    func stop() {
        holder.replace(with: nil)
    }
}
