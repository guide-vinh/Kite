import Observation

/// A move of the keyboard into a tool window asked for while something blocks it (UX1-18): a tool window key,
/// Maximize Terminal, ⌘T or Open Terminal Here pressed while a branch switch or a stash runs. Before, the key did
/// nothing, silently; now it waits and runs once the block ends.
///
/// - One move waits at a time: a newer one replaces it (the last key pressed wins).
/// - When the block ends, the move runs if `mayRun` allows it (the workspace: the branch popup closed, so no card is
///   left for the user to read); otherwise it is dropped.
/// - `isBlocked` must read observable state (`@Observable`): the queue watches it with `withObservationTracking`, so
///   it notices the end without polling.
@MainActor
final class FocusMoveQueue {
    /// Whether moves must wait now (the workspace: git runs for the branch popup).
    var isBlocked: @MainActor () -> Bool = { false }
    /// Whether the waiting move may still run once the block ended.
    var mayRun: @MainActor () -> Bool = { true }

    private var pending: (@MainActor () -> Void)?
    private var isWatching = false

    /// Whether a move waits for the block to end.
    var hasPendingMove: Bool {
        pending != nil
    }

    /// Runs `move` now when nothing blocks it (`true`); else keeps it, in place of a move already waiting, until the
    /// block ends (`false`).
    @discardableResult
    func perform(_ move: @escaping @MainActor () -> Void) -> Bool {
        guard isBlocked() else {
            move()
            return true
        }
        enqueue(move)
        return false
    }

    /// Keeps `move` until the block ends, in place of a move already waiting.
    func enqueue(_ move: @escaping @MainActor () -> Void) {
        pending = move
        watch()
    }

    private func watch() {
        guard !isWatching else { return }
        isWatching = true
        withObservationTracking {
            _ = isBlocked()
        } onChange: { [weak self] in
            // Called before the change is stored: look again once the main actor is free.
            Task { @MainActor [weak self] in
                self?.blockMayHaveEnded()
            }
        }
    }

    private func blockMayHaveEnded() {
        isWatching = false
        guard let move = pending else { return }
        guard !isBlocked() else {
            watch()
            return
        }
        pending = nil
        if mayRun() {
            move()
        }
    }
}
