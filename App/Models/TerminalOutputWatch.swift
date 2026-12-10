import Foundation

/// Waits for a tab's program to answer input (CHATSEND): its next chunk of output after an action, or a time limit.
/// The Chat composer's paste goes through it, so the Return that submits the paste is pressed only once the program
/// has read the paste and redrawn (Claude Code always does), never in the same read as the paste's end. The tab feeds
/// it each chunk (`noteOutput()`, from the session's `.output` signal); a program that prints nothing ends the wait at
/// the limit.
@MainActor
final class TerminalOutputWatch {
    private var waiters: [UUID: CheckedContinuation<Bool, Never>] = [:]

    /// The program printed a chunk: every wait ends (`true`).
    func noteOutput() {
        let ended = waiters
        waiters.removeAll()
        for waiter in ended.values {
            waiter.resume(returning: true)
        }
    }

    /// Runs `action`, then waits for the next chunk of output after it: `true` when one came, `false` when `limit`
    /// passed first (or `sleep` threw). The wait starts before `action` runs, so output that `action` itself causes at
    /// once is never missed.
    func output(
        after action: () -> Void,
        within limit: Duration,
        sleep: @escaping @Sendable (Duration) async throws -> Void
    ) async -> Bool {
        let id = UUID()
        return await withCheckedContinuation { continuation in
            waiters[id] = continuation
            action()
            guard waiters[id] != nil else {
                return
            }
            Task {
                // A thrown sleep (cancelled) ends the wait at once, as the limit does: the waiter never hangs. The
                // task keeps the watch until then, so a closed tab still ends its wait.
                try? await sleep(limit)
                self.endWait(id)
            }
        }
    }

    private func endWait(_ id: UUID) {
        waiters.removeValue(forKey: id)?.resume(returning: false)
    }
}
