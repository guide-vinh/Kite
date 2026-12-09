import CoreKit
import Foundation

/// Watches one run of a project task in its terminal session (step 47, FR-RUN-06): the first finished command whose
/// text is the task's line ends the run with its exit status; a command still running when the shell ended, or the
/// shell's end (the tab closed or restarted), ends it without a result. Chains the session's `onShellCommand`,
/// `onShellIntegrationStatusChange` and `onExit` after the callbacks set before (the command history's recorder, the
/// tab's status and agent state), which still run first, as `CommandHistoryRecorder` does. Ends once; afterwards it
/// only passes the calls on. Never logs the command text.
@MainActor
final class RunTaskTracker {
    let line: String
    /// The run's terminal tab (`tabClosed()` is called when it is gone).
    let tabID: UUID
    private(set) var isEnded = false
    private weak var session: (any TerminalSession)?
    private let onEnd: @MainActor (RunTaskEnd) -> Void
    /// Each change of the session's shell integration status while the run is not ended.
    var onStatusChange: (@MainActor (ShellIntegrationStatus) -> Void)?

    init(
        session: any TerminalSession, line: String, tabID: UUID, onEnd: @escaping @MainActor (RunTaskEnd) -> Void
    ) {
        self.session = session
        self.line = Self.normalized(line)
        self.tabID = tabID
        self.onEnd = onEnd
    }

    /// Starts watching (before the line is typed, or right after it was: nothing has run yet).
    func start() {
        guard let session else {
            end(.endedWithoutResult)
            return
        }
        let command = session.onShellCommand
        session.onShellCommand = { [weak self] finished in
            command?(finished)
            self?.receive(finished)
        }
        let status = session.onShellIntegrationStatusChange
        session.onShellIntegrationStatusChange = { [weak self] newStatus in
            status?(newStatus)
            guard let self, !isEnded else { return }
            onStatusChange?(newStatus)
        }
        let exit = session.onExit
        session.onExit = { [weak self] exitStatus in
            exit?(exitStatus)
            self?.end(.endedWithoutResult)
        }
    }

    /// The run's tab went away (closed): the run ends without a result.
    func tabClosed() {
        end(.endedWithoutResult)
    }

    private func receive(_ command: ShellCommand) {
        guard !isEnded, Self.normalized(command.text) == line else {
            return // Another command (typed by the user before the run's line came up) does not end the run.
        }
        guard let exitStatus = command.exitStatus else {
            end(.endedWithoutResult) // The shell ended while the command still ran.
            return
        }
        end(.finished(exitStatus: exitStatus))
    }

    private func end(_ result: RunTaskEnd) {
        guard !isEnded else {
            return
        }
        isEnded = true
        onEnd(result)
    }

    /// The line without the spaces and newlines around it (the shell reports the text as typed).
    private static func normalized(_ text: String) -> String {
        text.trimmingCharacters(in: .whitespacesAndNewlines)
    }
}
