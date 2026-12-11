import SwiftUI

/// A project window's content once its workspace is known: the workspace with its own error banner, titled with the
/// project's folder name ("<file> — <project>" while a file is open in the editor), with the window's unsaved-changes
/// dialog and the Search Everywhere card (also Go to File, Find Action), the Recent Files card, the Go to Line card or
/// the Find in Files popup (centred, `FindInFilesPopup`), the Command History card (FR-TERM-21) with its Clear
/// History question (`CommandHistoryDialogs`), the branch popup (`BranchPopupOverlay`) or the discard card
/// (`GitDiscardOverlay`) or the amend card (`GitAmendOverlay`) over everything, and published to the menu commands as
/// the key window's workspace
/// (`\.workspace`). Each card's scrim reads the card's live presented state and what an outside click does
/// (`\.popupScrimBehavior`): the branch popup and Command History let the click through, the other cards are modal
/// (UX1-05); every scrim is inert from the moment its card is dismissed (UX1-06).
///
/// The terminal's Terminate / Cancel dialog sits on the inner workspace view, inside a container that carries the
/// unsaved-changes dialog, so two confirmation dialogs never sit on the same view.
///
/// In a project window's stack (`ProjectWindowSlot`, UX1-01, `standsAlone` off) the window applies the chrome itself,
/// once for the shown project, and the shown project's slot publishes it to the menus: nothing here depends on
/// whether the project is shown, so a switch does not re-render it.
struct ProjectWindowContent: View {
    let viewModel: WorkspaceViewModel
    /// Applies the window's chrome and title and publishes the workspace to the menus here (a window holding this
    /// content alone).
    var standsAlone = true
    /// The project rail: its width sets the window's minimum width.
    @Environment(\.projectRail) private var projectRail
    /// The app-wide project switcher: this window shows its card only while it was presented here.
    @Environment(\.projectSwitcher) private var projectSwitcher
    /// The app-wide sessions board: this window shows its card (G3, form B prototype) while presented here.
    @Environment(\.sessionsBoard) private var sessionsBoard
    /// The app's worktree actions (G5): their sheet and alerts show in the window they were started from.
    @Environment(\.worktreeActions) private var worktreeActions
    /// The app's trust step (GITTRUST): its sheet shows in the window the git action was started from.
    @Environment(\.repositoryTrust) private var repositoryTrust
    /// The app's Send to Coordinator… (G9): its sheet shows in the window of the tab's project.
    @Environment(\.hubHandoff) private var hubHandoff
    /// The coordinator's introduction (HUBINTRO); `nil` in renders.
    @Environment(\.coordinatorIntro) private var coordinatorIntro
    @Environment(\.uiScale) private var scale
    @Environment(\.locale) private var locale
    @Environment(\.projectContentRenderLog) private var renderLog

    var body: some View {
        renderLog?.record(viewModel.project.url)
        return withWindowChrome(layers)
            .unsavedChangesDialog(viewModel.unsavedChanges)
            .modifier(WorkspacePublisher(workspace: standsAlone ? viewModel : nil))
    }

    private var layers: some View {
        VStack(spacing: 0) {
            WorkspaceView(viewModel: viewModel, publishesToMenus: standsAlone) {
                ErrorBannerView(
                    message: viewModel.bannerMessage(bundle: LocalizedBundle.bundle(for: locale), locale: locale),
                    isNotice: viewModel.errors.isNotice,
                    retry: retry,
                    dismiss: viewModel.dismissError
                )
            }
            .environment(\.reopenClosedTabWorkspace, viewModel)
            .terminalTerminationDialog(viewModel.terminal.terminationPrompter)
            .updateWaitDialog(viewModel.terminal.updateWaitPrompter)
        }
        .background {
            CommandHistoryDialogs(viewModel: viewModel.commandHistory, projectName: viewModel.projectName)
            GitMarkResolvedDialog(changes: viewModel.changes)
            FileImportDialog(prompter: viewModel.actions.drops.prompter)
            if let worktreeActions {
                WorktreeDialogs(actions: worktreeActions, project: viewModel.project.url)
            }
            if let repositoryTrust {
                RepositoryTrustDialog(trust: repositoryTrust, project: viewModel.project.url)
            }
            if let hubHandoff {
                HubHandoffDialogs(handoff: hubHandoff, project: viewModel.project.url)
            }
            if let coordinatorIntro {
                CoordinatorIntroDialogs(intro: coordinatorIntro, window: .project(viewModel.project.url))
            }
        }
        .overlay {
            findPopup
        }
        .overlay(alignment: .top) {
            topCard
        }
        .overlay {
            branchPopup
        }
        .overlay {
            discardCard
        }
        .overlay {
            amendCard
        }
        .frame(
            minWidth: projectRail?.windowMinWidth(at: scale) ?? scale.length(Layout.windowMinWidth),
            minHeight: scale.length(Layout.windowMinHeight)
        )
    }

    @ViewBuilder
    private func withWindowChrome(_ content: some View) -> some View {
        if standsAlone {
            content.windowChrome(.workspace, title: viewModel.windowTitle)
        } else {
            content
        }
    }

    /// The banner's Retry while it shows a watcher failure (FR-TREE-10).
    private var retry: LabeledAction? {
        guard viewModel.errors.watchFailure != nil else {
            return nil
        }
        let title = WatchFailure.retryTitle(bundle: LocalizedBundle.bundle(for: locale), locale: locale)
        return LabeledAction(title: Text(verbatim: title)) { [viewModel] in
            Task { await viewModel.retryWatching() }
        }
    }

    /// A popup card is inserted as it is (it runs its own appear animation, `QuickOpenCard`) and fades out over
    /// `Timing.popupDismiss` when it is dismissed. The animation is scoped to the overlay, so nothing else animates.
    private static var popupTransition: AnyTransition {
        .asymmetric(insertion: .identity, removal: .opacity)
    }

    private var findPopup: some View {
        ZStack {
            if viewModel.findPopup.isPresented {
                FindInFilesPopup(popup: viewModel.findPopup, icons: viewModel.icons, style: viewModel.findPreviewStyle)
                    .environment(\.popupScrimBehavior, .modal { [popup = viewModel.findPopup] in popup.isPresented })
                    .transition(Self.popupTransition)
            }
        }
        .animation(Motion.popupDismiss, value: viewModel.findPopup.isPresented)
    }

    /// Anchored under the branch button, which the view model has measured (`BranchPopupOverlay`).
    private var branchPopup: some View {
        ZStack {
            if viewModel.branchPopup.isPresented {
                BranchPopupOverlay(viewModel: viewModel.branchPopup)
                    .environment(
                        \.popupScrimBehavior, .passesThrough { [popup = viewModel.branchPopup] in popup.isPresented }
                    )
                    .transition(Self.popupTransition)
            }
        }
        .animation(Motion.popupDismiss, value: viewModel.branchPopup.isPresented)
    }

    /// The confirmation of a discard in the Changes panel, or of one hunk's discard in a diff tab.
    private var discardCard: some View {
        ZStack {
            if let card = viewModel.changes.discardCard(locale: locale) {
                GitDiscardOverlay(viewModel: viewModel.changes, card: card)
                    .environment(\.popupScrimBehavior, .modal { [changes = viewModel.changes] in
                        changes.discardRequest != nil
                    })
                    .transition(Self.popupTransition)
            } else if let request = viewModel.changes.hunkDiscard {
                GitHunkDiscardOverlay(viewModel: viewModel.changes, request: request)
                    .environment(\.popupScrimBehavior, .modal { [changes = viewModel.changes] in
                        changes.hunkDiscard != nil
                    })
                    .transition(Self.popupTransition)
            }
        }
        .animation(
            Motion.popupDismiss,
            value: viewModel.changes.discardRequest != nil || viewModel.changes.hunkDiscard != nil
        )
    }

    /// The confirmation of Amend in the commit area.
    private var amendCard: some View {
        ZStack {
            if let card = viewModel.commit.amendCard {
                GitAmendOverlay(viewModel: viewModel.commit, card: card)
                    .environment(\.popupScrimBehavior, .modal { [commit = viewModel.commit] in
                        commit.amendCard != nil
                    })
                    .transition(Self.popupTransition)
            }
        }
        .animation(Motion.popupDismiss, value: viewModel.commit.amendCard != nil)
    }

    private var topCard: some View {
        ZStack(alignment: .top) {
            if let projectSwitcher, isProjectSwitcherPresented {
                ProjectSwitcherOverlay(viewModel: projectSwitcher)
                    .environment(\.popupScrimBehavior, .modal { [url = viewModel.project.url] in
                        projectSwitcher.isPresented(in: url)
                    })
                    .transition(Self.popupTransition)
            } else if viewModel.searchEverywhere.isPresented {
                SearchEverywhereOverlay(viewModel: viewModel.searchEverywhere, icons: viewModel.icons)
                    .environment(\.popupScrimBehavior, .modal { [search = viewModel.searchEverywhere] in
                        search.isPresented
                    })
                    .transition(Self.popupTransition)
            } else if viewModel.quickOpen.isPresented {
                QuickOpenOverlay(viewModel: viewModel.quickOpen, icons: viewModel.icons)
                    .environment(\.popupScrimBehavior, .modal { [quickOpen = viewModel.quickOpen] in
                        quickOpen.isPresented
                    })
                    .transition(Self.popupTransition)
            } else if viewModel.goToLine.isPresented {
                GoToLineOverlay(viewModel: viewModel.goToLine)
                    .environment(\.popupScrimBehavior, .modal { [goToLine = viewModel.goToLine] in
                        goToLine.isPresented
                    })
                    .transition(Self.popupTransition)
            } else if viewModel.commandHistory.isPresented {
                CommandHistoryOverlay(
                    viewModel: viewModel.commandHistory, fontName: viewModel.terminal.appearance.terminalFontName
                )
                .environment(\.popupScrimBehavior, .passesThrough { [history = viewModel.commandHistory] in
                    history.isPresented
                })
                .transition(Self.popupTransition)
            } else if let sessionsBoard, viewModel.sessionsBoardCard.isPresented {
                SessionsBoardOverlay(board: sessionsBoard, card: viewModel.sessionsBoardCard)
                    .environment(\.popupScrimBehavior, .modal { [card = viewModel.sessionsBoardCard] in
                        card.isPresented
                    })
                    .transition(Self.popupTransition)
            }
        }
        .animation(Motion.popupDismiss, value: viewModel.sessionsBoardCard.isPresented)
        .animation(Motion.popupDismiss, value: viewModel.searchEverywhere.isPresented)
        .animation(Motion.popupDismiss, value: viewModel.quickOpen.isPresented)
        .animation(Motion.popupDismiss, value: viewModel.goToLine.isPresented)
        .animation(Motion.popupDismiss, value: viewModel.commandHistory.isPresented)
        .animation(Motion.popupDismiss, value: isProjectSwitcherPresented)
    }

    private var isProjectSwitcherPresented: Bool {
        projectSwitcher?.isPresented(in: viewModel.project.url) ?? false
    }
}
