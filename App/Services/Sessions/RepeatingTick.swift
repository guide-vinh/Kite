import Foundation

/// A main-actor action every `interval` until stopped (the session rows' clock while the menu bar panel or a sessions
/// board is open). Starting again restarts it; stopping when stopped does nothing. Released, it cancels its loop
/// (G3-B):
/// the task lives in a `Sendable` holder that the nonisolated `deinit` can reach, so nothing keeps sleeping after the
/// owner is gone.
@MainActor
final class RepeatingTick {
    let interval: Duration
    private let holder = RepeatingTickTaskHolder()

    init(interval: Duration) {
        self.interval = interval
    }

    deinit {
        holder.replace(with: nil)
    }

    var isRunning: Bool {
        holder.isSet
    }

    /// Runs `action` every `interval` from now on (never at once); a running tick is stopped first.
    func start(_ action: @escaping @MainActor () -> Void) {
        let interval = interval
        holder.replace(with: Task { @MainActor in
            while true {
                do {
                    try await Task.sleep(for: interval)
                } catch {
                    return // Cancelled: stopped or released.
                }
                action()
            }
        })
    }

    func stop() {
        holder.replace(with: nil)
    }
}
