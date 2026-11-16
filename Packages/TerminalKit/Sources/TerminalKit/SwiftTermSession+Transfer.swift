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
    }

    /// The shell was started and has not been ended or exited.
    var isShellRunning: Bool {
        if case .running = state {
            return true
        }
        return false
    }
}
