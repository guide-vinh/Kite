import AppKit

/// Decides whether the app may quit (⌘Q): at once when no open document has unsaved changes and no terminal session
/// runs; otherwise later, after asking Terminate / Cancel once for every busy terminal tab (if any), then once per
/// window with unsaved changes (Save All / Don't Save / Cancel, listing its dirty files), in open order. Cancel (or a
/// failed save) cancels the quit.
@MainActor
final class TerminationGuard {
    /// The workspaces that may hold unsaved changes (the registry's open workspaces).
    private let workspaces: @MainActor () -> [WorkspaceViewModel]

    init(workspaces: @escaping @MainActor () -> [WorkspaceViewModel]) {
        self.workspaces = workspaces
    }

    /// The answer to `applicationShouldTerminate(_:)`. With unsaved changes it returns `.terminateLater` and, once
    /// every question is answered, calls `reply` with `true` (quit) or `false` (cancel the quit), as
    /// `NSApplication.reply(toApplicationShouldTerminate:)` expects.
    ///
    /// Running terminal sessions are probed first: if any window has a tab that runs more than its idle shell, ONE
    /// Terminate / Cancel question lists them all (in the first such window); Cancel cancels the quit before any save
    /// question.
    func shouldTerminate(reply: @escaping @MainActor (Bool) -> Void) -> NSApplication.TerminateReply {
        let open = workspaces()
        let dirty = open.filter(\.editorTabs.isDirty)
        let running = open.filter(\.terminal.hasRunningSessions)
        guard !dirty.isEmpty || !running.isEmpty else {
            return .terminateNow
        }
        Task {
            guard await confirmTerminatingProcesses(in: running) else {
                reply(false)
                return
            }
            for workspace in dirty {
                guard await workspace.confirmLeaving(.quit) else {
                    reply(false)
                    return
                }
            }
            reply(true)
        }
        return .terminateLater
    }

    /// Probes every window's tabs (open order) and asks once, in the first window with a busy tab, listing each busy
    /// tab with its project. `true` when nothing is busy or the user chose Terminate.
    private func confirmTerminatingProcesses(in workspaces: [WorkspaceViewModel]) async -> Bool {
        var entries: [TerminalBusyTab] = []
        var prompter: TerminalTerminationPrompter?
        for workspace in workspaces {
            let busy = await workspace.terminal.busyTabs()
            guard !busy.isEmpty else { continue }
            prompter = prompter ?? workspace.terminal.terminationPrompter
            entries += busy.map { $0.inProject(workspace.projectName) }
        }
        guard let prompter else {
            return true
        }
        return await prompter.ask(TerminalTerminationPrompt(scope: .quit, entries: entries))
    }
}
