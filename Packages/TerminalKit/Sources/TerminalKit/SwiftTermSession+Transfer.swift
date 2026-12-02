import CoreKit

/// Drops and ⌘V of files and images on the SwiftTerm engine (step 50 W2, A8): the view types through `insert(text:)`,
/// takes them only while the shell runs, and asks the foreground inspection whether Claude Code or Codex runs.
extension SwiftTermSession {
    func wireTransfer(of view: KiteTerminalView) {
        view.onInsertText = { [weak self] text in
            self?.insert(text: text)
        }
        view.transfer.isAccepting = { [weak self] in
            self?.isShellRunning ?? false
        }
        view.transfer.agentInForeground = { [weak self] in
            await self?.foregroundActivity().runsAIAgent ?? false
        }
        // CODEXNL: Shift-Return's bytes depend on the agent in the foreground at the key, read at once.
        view.foregroundAgent = { [weak self] in
            self?.foregroundAgentNow
        }
    }

    /// The agent CLI in the foreground now (Shift-Return, CODEXNL): the shell pid and the pty master are read here, on
    /// the main actor where `terminate()` also runs, so the descriptor cannot be closed meanwhile; `nil` when the
    /// shell is not running.
    var foregroundAgentNow: AgentToolKind? {
        guard case let .running(pid) = state, let master = terminalView.process?.childfd, master >= 0 else {
            return nil
        }
        return LibprocForegroundProcessInspector.foregroundAgent(shellPID: pid, terminalDescriptor: master)
    }

    /// The shell was started and has not been ended or exited.
    var isShellRunning: Bool {
        if case .running = state {
            return true
        }
        return false
    }
}
