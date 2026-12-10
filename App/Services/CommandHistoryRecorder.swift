import CoreKit
import Foundation

/// Records the commands of one project's terminal sessions into the command history (brief 49 Peer 2, FR-TERM-20):
/// every tab of the panel, whatever its folder, writes into the history of the panel's project (its canonical
/// root, `Project.url`). Only while `AppSettings.terminalCommandHistory` is on; turning it off stops recording and
/// keeps what is saved (plan 49 §7.2). Also passes each session's shell integration status changes on, so an open
/// Command History card can update its note. Never logs command text.
@MainActor
final class CommandHistoryRecorder {
    /// `nil` (tests without history, the app under test): nothing is recorded.
    let store: (any CommandHistoryStore)?
    let project: URL
    private let isEnabled: @MainActor () -> Bool
    /// After a command was recorded (the card reloads when shown).
    var onRecorded: (@MainActor () -> Void)?
    /// After a session's shell integration status changed.
    var onStatusChange: (@MainActor () -> Void)?
    /// The latest recording (awaited by tests).
    private(set) var lastRecording: Task<Void, Never>?

    init(store: (any CommandHistoryStore)?, project: URL, isEnabled: @escaping @MainActor () -> Bool) {
        self.store = store
        self.project = project
        self.isEnabled = isEnabled
    }

    /// Records `session`'s commands from now on (called before the session starts).
    func observe(_ session: any TerminalSession) {
        session.onShellCommand = { [weak self] command in
            self?.record(command)
        }
        session.onShellIntegrationStatusChange = { [weak self] _ in
            self?.onStatusChange?()
        }
    }

    /// Records `command` into the project's history when recording is on.
    func record(_ command: ShellCommand) {
        guard let store, isEnabled() else {
            return
        }
        let project = project
        lastRecording = Task { [weak self] in
            await store.record(command, project: project)
            self?.onRecorded?()
        }
    }

    /// Writes what is not saved yet (project close).
    func flush() {
        guard let store else {
            return
        }
        Task {
            await store.flush()
        }
    }
}
