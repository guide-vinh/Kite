import Foundation

/// A main-actor action every `interval` until stopped (the session rows' clock while the menu bar panel or a sessions
/// board is open). Starting again restarts it; stopping when stopped does nothing.
@MainActor
final class RepeatingTick {
    let interval: Duration
    private var task: Task<Void, Never>?

    init(interval: Duration) {
        self.interval = interval
    }

    var isRunning: Bool {
        task != nil
    }

    /// Runs `action` every `interval` from now on (never at once); a running tick is stopped first.
    func start(_ action: @escaping @MainActor () -> Void) {
        stop()
        let interval = interval
        task = Task { @MainActor in
            while true {
                do {
                    try await Task.sleep(for: interval)
                } catch {
                    return // Cancelled: stopped.
                }
                action()
            }
        }
    }

    func stop() {
        task?.cancel()
        task = nil
    }
}
