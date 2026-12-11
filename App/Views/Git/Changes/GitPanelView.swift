import EditorKit
import SwiftUI

/// The Changes tab: loading, not-a-repository, unavailable, or the staging list (`GitChangesListView`) or the
/// "No changes" state over the commit area (`CommitAreaView`). The branch is the sidebar header's button
/// (`SidebarBranchButton`), never repeated here.
struct GitPanelView: View {
    let viewModel: GitPanelViewModel
    let changes: GitChangesViewModel
    /// "This session" (G2): the filter over the list and the session's rows.
    let sessionChanges: SessionChangesViewModel
    /// "Against <base>" (G5-C): a linked worktree's list against the merge base with its base branch.
    let baseChanges: BaseChangesViewModel
    let commit: CommitViewModel
    let actions: FileTreeActionsViewModel
    /// The workspace's selected file.
    let selectedURL: URL?
    /// The active tab's diff; `nil` when it is not a diff tab.
    let activeDiff: DiffViewHandle?
    /// The Changes tool window's focus: its key focuses the list, Esc returns to the editor.
    let focus: ToolWindowFocus
    /// A double click on a row: open its file in a permanent editor tab (a single click selects = preview tab).
    @State private var panelHeight: CGFloat = 0
    @Environment(\.uiScale) private var scale

    var body: some View {
        state
            // The target follows the terminal tabs' baselines: a new one reloads, none falls back to "All changes".
            .onChange(of: sessionChanges.target, initial: true) {
                sessionChanges.targetChanged()
            }
    }

    @ViewBuilder private var state: some View {
        switch viewModel.state {
        case .waitingForEnvironment, .loading:
            LoadingStateView(label: Text("git.loading", tableName: "Workspace"))
        case .notARepository:
            EmptyStateView(
                style: .compact,
                systemImage: SymbolName.notARepository,
                title: Text("git.notARepository.title", tableName: "Workspace"),
                message: Text("git.notARepository.message", tableName: "Workspace"),
                link: openInTerminal,
                placement: .sidebarTop
            )
        case .unavailable:
            EmptyStateView(
                style: .compact,
                systemImage: SymbolName.gitUnavailable,
                title: Text("git.unavailable.title", tableName: "Workspace"),
                message: Text("git.unavailable.message", tableName: "Workspace"),
                placement: .sidebarTop
            )
        case let .ready(presentation):
            changes(presentation)
        }
    }

    /// The list or the clean state, and the commit area pinned under it: a clean repository still shows it.
    private func changes(_ presentation: GitStatusPresentation) -> some View {
        VStack(spacing: 0) {
            if let base = baseChanges.base {
                ChangesFilterMenu(
                    choices: ChangesFilter.choices(hasSession: sessionChanges.target != nil, hasBase: true),
                    selected: sessionChanges.filter, baseBranch: base.branch, select: sessionChanges.select
                )
            } else if sessionChanges.target != nil {
                ChangesFilterBar(
                    choices: ChangesFilter.choices(hasSession: true, hasBase: false), selected: sessionChanges.filter,
                    select: sessionChanges.select
                )
            }
            content(presentation)
                .frame(minHeight: 0, maxHeight: .infinity)
                .clipped()
                .overlay(alignment: .bottom) {
                    CommitToastView(success: commit.success)
                }
            CommitAreaView(
                viewModel: commit,
                room: PopupGeometry.room(contentHeight: panelHeight, top: scale.length(Layout.commitListMinHeight)),
                escape: focus.escape
            )
        }
        .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { panelHeight = $0 }
    }

    @ViewBuilder private func content(_ presentation: GitStatusPresentation) -> some View {
        if sessionChanges.showsSession {
            SessionChangesListView(sessionChanges: sessionChanges, actions: actions, focus: focus)
        } else if sessionChanges.filter == .base, baseChanges.base != nil {
            BaseChangesListView(baseChanges: baseChanges, actions: actions, focus: focus)
        } else if presentation.isClean {
            EmptyStateView(
                style: .compact,
                systemImage: SymbolName.clean,
                title: Text("git.clean.title", tableName: "Workspace"),
                message: Text("git.clean.message", tableName: "Workspace"),
                placement: .sidebarTop
            )
        } else {
            GitChangesListView(
                presentation: presentation, changes: changes, actions: actions, selectedURL: selectedURL,
                activeDiff: activeDiff, focus: focus, onCommit: commit.commit
            )
        }
    }

    /// The not-a-repository link: a new terminal tab in the project folder (the tree background's Open Terminal Here).
    private var openInTerminal: LabeledAction {
        let menu = actions.menu(for: .treeBackground, canPaste: false) // Only its terminal item is used.
        return LabeledAction(
            title: Text("git.notARepository.openInTerminal", tableName: "Workspace"),
            isEnabled: menu.isEnabled(.openTerminalHere)
        ) {
            actions.perform(.openTerminalHere, from: menu)
        }
    }
}
