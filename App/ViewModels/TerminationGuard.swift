import AppKit

/// Decides whether the app may quit (⌘Q): at once when no open document has unsaved changes and no terminal session
/// runs; otherwise later, after asking Terminate / Cancel once for every busy terminal tab (if any), then once per
/// window with unsaved changes (Save All / Don't Save / Cancel, listing its dirty files), in open order. Cancel (or a
/// failed save) cancels the quit.
///
/// The windows stay usable while a question is open (each question is a sheet on one window), so the windows are
/// read again after every question: a window that became dirty meanwhile is asked too, one that was closed is
/// skipped, and one already answered is asked again only if it was edited since its answer. Before each question its
/// window is brought forward (`bringForward`), so the sheet is never hidden behind other windows or in the Dock.
///
/// The same questions close a project window that holds several projects (`scope: .window`, `reason: .closeWindow`):
/// its workspaces stand in for the open windows, and bringing one forward makes it the window's active project.
@MainActor
final class TerminationGuard {
    /// The workspaces that may hold unsaved changes (the registry's open workspaces).
    private let workspaces: @MainActor () -> [WorkspaceViewModel]
    /// Brings the window of a workspace forward right before a question is asked in it.
    private let bringForward: @MainActor (WorkspaceViewModel) -> Void
    /// What the Terminate / Cancel question says is closing.
    private let scope: TerminalTerminationPrompt.Scope
    /// What the Save All / Don't Save / Cancel question says is closing.
    private let reason: UnsavedChangesPrompt.Reason
    /// Runs once the quit is decided, before the app goes (the command history's unsaved commands, FR-TERM-20);
    /// `nil`: nothing to write, and a quit with nothing to ask is immediate.
    private let beforeQuit: (@MainActor () async -> Void)?

    /// A window whose save question was answered, and its `EditorTabsViewModel.unsavedEdits` after the answer.
    private typealias Answered = (workspace: WorkspaceViewModel, edits: [UUID: Int])

    init(
        workspaces: @escaping @MainActor () -> [WorkspaceViewModel],
        bringForward: @escaping @MainActor (WorkspaceViewModel) -> Void = { $0.bringWindowForward() },
        scope: TerminalTerminationPrompt.Scope = .quit,
        reason: UnsavedChangesPrompt.Reason = .quit,
        beforeQuit: (@MainActor () async -> Void)? = nil
    ) {
        self.beforeQuit = beforeQuit
        self.workspaces = workspaces
        self.bringForward = bringForward
        self.scope = scope
        self.reason = reason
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
        let running = open.filter(\.terminal.hasRunningSessions)
        guard open.contains(where: \.editorTabs.isDirty) || !running.isEmpty else {
            guard let beforeQuit else {
                return .terminateNow
            }
            Task {
                await beforeQuit()
                reply(true)
            }
            return .terminateLater
        }
        Task {
            guard await confirmTerminatingProcesses(in: running) else {
                reply(false)
                return
            }
            let quits = await confirmUnsavedChanges()
            if quits {
                await beforeQuit?()
            }
            reply(quits)
        }
        return .terminateLater
    }

    /// Asks Save All / Don't Save / Cancel in every window that has unsaved changes when its turn comes. `false` as
    /// soon as one question is cancelled (or a save fails).
    private func confirmUnsavedChanges() async -> Bool {
        // The windows answered during this quit, with their unsaved edits right after the answer (holding the
        // workspace keeps its identity unique for the comparison).
        var answered: [Answered] = []
        while let workspace = nextWindowToAsk(answered: answered) {
            bringForward(workspace)
            guard await workspace.confirmLeaving(reason) else {
                return false
            }
            answered.removeAll { $0.workspace === workspace }
            answered.append((workspace, workspace.editorTabs.unsavedEdits))
        }
        return true
    }

    /// The first open window (read now) with unsaved changes that was not asked yet, or was edited since its answer.
    private func nextWindowToAsk(answered: [Answered]) -> WorkspaceViewModel? {
        workspaces().first { workspace in
            guard workspace.editorTabs.isDirty else {
                return false
            }
            let answer = answered.first { $0.workspace === workspace }
            return answer?.edits != workspace.editorTabs.unsavedEdits
        }
    }

    /// Probes every window's tabs (open order) and asks once, in the first window with a busy tab, listing each busy
    /// tab with its project. `true` when nothing is busy or the user chose Terminate.
    private func confirmTerminatingProcesses(in workspaces: [WorkspaceViewModel]) async -> Bool {
        var entries: [TerminalBusyTab] = []
        var asking: WorkspaceViewModel?
        for workspace in workspaces {
            await workspace.terminal.captureFolders() // The restore's folders, read while the shells still run.
            let busy = await workspace.terminal.busyTabs()
            guard !busy.isEmpty else { continue }
            asking = asking ?? workspace
            entries += busy.map { $0.inProject(workspace.projectName) }
        }
        guard let asking else {
            return true
        }
        bringForward(asking)
        return await asking.terminal.terminationPrompter.ask(TerminalTerminationPrompt(scope: scope, entries: entries))
    }
}
