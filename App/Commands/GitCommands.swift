import SwiftUI

/// The Git menu (git spec §1, §4, §6): Branches… and Commit… for the key project window, then Stage All, Unstage All
/// and Discard Changes… for the Changes list, Review Session Changes (G2) and Remove Worktree… (G5). Branches… and
/// Commit… act on `\.workspace`, so they are disabled while the Welcome window (or no window) is key, and in a folder
/// that is not a repository. As a menu key equivalent ⌃⇧` is
/// handled by the main menu before the focused view, so the terminal never receives it. Commit… has no key: ⌘↩ commits,
/// and only from the field and the list (`ShortcutKeyCatcher`).
///
/// The Changes items act on `\.gitChanges`, published only while the Changes list has focus: elsewhere they are
/// disabled
/// and a disabled item's key equivalent goes on to the focused view, so ⌥⌘S and ⌥⌘U stage nothing from the terminal or
/// the editor. Discard Changes… only asks: the card does the discarding.
struct GitCommands: Commands {
    /// The current keymap (`KeymapSettingsViewModel.keymap`, passed by value so a new preset is a new input and SwiftUI
    /// rebuilds the items' key equivalents).
    let keymap: Keymap
    /// Remove Worktree… (G5).
    let worktrees: WorktreeActions
    @FocusedValue(\.workspace) private var workspace: WorkspaceViewModel?
    @FocusedValue(\.gitChanges) private var changes: GitChangesViewModel?

    var body: some Commands {
        CommandMenu(Text("git.menu.title", tableName: "Git")) {
            Button {
                workspace?.toggleBranches()
            } label: {
                Text("git.branch.open", tableName: "Git")
            }
            .keyboardShortcut(keymap.shortcut(for: .branches))
            .disabled(workspace?.branchPopup.isAvailable != true)
            Divider()
            Button {
                changes?.stageAll()
            } label: {
                Text("git.menu.stageAll", tableName: "Git")
            }
            .keyboardShortcut(keymap.shortcut(for: .stageAll))
            .disabled(changes?.canStageAll != true)
            Button {
                changes?.unstageAll()
            } label: {
                Text("git.menu.unstageAll", tableName: "Git")
            }
            .keyboardShortcut(keymap.shortcut(for: .unstageAll))
            .disabled(changes?.canUnstageAll != true)
            Button {
                workspace?.showCommitField()
            } label: {
                Text("git.menu.commit", tableName: "Git")
            }
            .disabled(workspace?.commit.isAvailable != true)
            Button {
                changes?.requestDiscardOfSelection()
            } label: {
                Text("git.menu.discard", tableName: "Git")
            }
            .disabled(changes?.canDiscardSelection != true)
            Divider()
            reviewSessionChanges
            Divider()
            removeWorktree
        }
    }

    /// Remove Worktree… (G5) for the key window's project when it is a linked worktree; disabled otherwise, its help
    /// then says why ("This is the main worktree", "Not a worktree"). Only starts the dialogs.
    private var removeWorktree: some View {
        let reason = worktrees.removalUnavailableReason(workspace?.project.url)
        return Button {
            guard let url = workspace?.project.url else { return }
            Task { await worktrees.remove(url, origin: url) }
        } label: {
            Text("git.menu.removeWorktree", tableName: "Git")
        }
        .disabled(reason != nil)
        .help(Text(verbatim: reason?.text() ?? ""))
    }

    /// Review Session Changes (G2, FR-GIT-25): the Changes tool window on "This session". Disabled without a session
    /// target; its help then says why.
    private var reviewSessionChanges: some View {
        let reason = workspace.map(\.sessionChanges.unavailableReason) ?? .noAISession
        return Button {
            workspace?.reviewSessionChanges()
        } label: {
            Text("git.menu.reviewSession", tableName: "Git")
        }
        .keyboardShortcut(keymap.shortcut(for: .reviewSessionChanges))
        .disabled(reason != nil)
        .help(Text(verbatim: reason?.text() ?? ""))
    }
}
