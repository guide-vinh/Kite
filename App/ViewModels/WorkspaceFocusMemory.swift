import Observation

/// Remembers which part of one project's views last had the keyboard (UX1-02), so that showing the project again in
/// its window gives the keyboard back to it, and not to the terminal.
///
/// - While the project is shown, every focus gain is recorded (`current` must read observable state: the memory
///   watches it with `withObservationTracking`). Losses are not: the switch takes the keyboard away from the project
///   it leaves, and the owner must survive that.
/// - `hide()` freezes the owner (read once more, in case the last gain is not delivered yet).
/// - `show()` returns the owner to restore.
/// - `blocksTerminalSelfFocus`: the terminal must not take the keyboard on its own (a tab shown, a session restarted)
///   while the project is hidden (its views stay in the window, invisible), nor while a restore to another owner runs
///   (`beginRestore(_:)`, until the next focus gain).
@MainActor
final class WorkspaceFocusMemory {
    /// The owner from the views' focus reports now (`nil`: none of them has the keyboard).
    var current: @MainActor () -> WorkspaceFocusOwner? = { nil } {
        didSet { watch() }
    }

    /// The last owner recorded while the project was shown.
    private(set) var owner: WorkspaceFocusOwner?
    private(set) var isShown = true
    private var restore: WorkspaceFocusOwner.Restore?
    private var watchGeneration = 0

    var blocksTerminalSelfFocus: Bool {
        guard isShown else {
            return true
        }
        return restore?.blocksTerminalSelfFocus ?? false
    }

    /// Another project of the window is shown: the owner is kept until `show()`. Returns whether a part of this
    /// project has the keyboard now (the window must take it away: the views stay, invisible).
    @discardableResult
    func hide() -> Bool {
        guard isShown else { return false }
        let now = current()
        record(now)
        isShown = false
        restore = nil
        return now != nil
    }

    /// The project is shown again: `true` and the owner to give the keyboard back to (`nil`: none was recorded);
    /// `false` when the project was not hidden.
    func show() -> (wasHidden: Bool, owner: WorkspaceFocusOwner?) {
        guard !isShown else { return (false, nil) }
        isShown = true
        return (true, owner)
    }

    /// A restore that asked `restore`'s view to take the keyboard: it decides `blocksTerminalSelfFocus` until the
    /// next focus gain.
    func beginRestore(_ restore: WorkspaceFocusOwner.Restore) {
        self.restore = restore
    }

    private func record(_ gained: WorkspaceFocusOwner?) {
        guard let gained else { return }
        owner = gained
        restore = nil // The keyboard went somewhere: the restore is over.
    }

    private func watch() {
        watchGeneration += 1
        let generation = watchGeneration
        withObservationTracking {
            _ = current()
        } onChange: { [weak self] in
            // Called before the change is stored: read it once the main actor is free.
            Task { @MainActor [weak self] in
                self?.focusChanged(generation: generation)
            }
        }
    }

    private func focusChanged(generation: Int) {
        guard generation == watchGeneration else { return }
        if isShown {
            record(current())
        }
        watch()
    }
}
