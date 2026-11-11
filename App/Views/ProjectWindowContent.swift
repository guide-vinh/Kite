import SwiftUI

/// A project window's content once its workspace is known: the workspace with its own error banner, titled with the
/// project's folder name ("<file> — <project>" while a file is open in the editor), with the window's unsaved-changes
/// dialog and the Search Everywhere card (also Go to File, Find Action), the Recent Files card, the Go to Line card or
/// the Find in Files popup (centred, `FindInFilesPopup`), the Command History card (FR-TERM-21) with its Clear
/// History question (`CommandHistoryDialogs`), the branch popup (`BranchPopupOverlay`) or the discard card
/// (`GitDiscardOverlay`) or the amend card (`GitAmendOverlay`) over everything, and published to the menu commands as
/// the key window's workspace
/// (`\.workspace`).
///
/// The terminal's Terminate / Cancel dialog sits on the inner workspace view, inside a container that carries the
/// unsaved-changes dialog, so two confirmation dialogs never sit on the same view.
struct ProjectWindowContent: View {
    let viewModel: WorkspaceViewModel
    /// The project rail: its width sets the window's minimum width.
    @Environment(\.projectRail) private var projectRail
    /// The app-wide project switcher: this window shows its card only while it was presented here.
    @Environment(\.projectSwitcher) private var projectSwitcher
    @Environment(\.uiScale) private var scale
    @Environment(\.locale) private var locale

    var body: some View {
        VStack(spacing: 0) {
            WorkspaceView(viewModel: viewModel) {
                ErrorBannerView(
                    message: viewModel.bannerMessage(bundle: LocalizedBundle.bundle(for: locale), locale: locale),
                    retry: retry,
                    dismiss: viewModel.dismissError
                )
            }
            .terminalTerminationDialog(viewModel.terminal.terminationPrompter)
        }
        .background {
            CommandHistoryDialogs(viewModel: viewModel.commandHistory, projectName: viewModel.projectName)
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
        .windowChrome(.workspace, title: viewModel.windowTitle)
        .unsavedChangesDialog(viewModel.unsavedChanges)
        .focusedSceneValue(\.workspace, viewModel)
    }

    /// The banner's Retry while it shows a watcher failure (FR-TREE-10).
    private var retry: LabeledAction? {
        guard viewModel.errors.watchFailure != nil else {
            return nil
        }
        let title = WatchFailure.retryTitle(bundle: LocalizedBundle.bundle(for: locale), locale: locale)
        return LabeledAction(title: Text(verbatim: title)) { [viewModel] in
            viewModel.retryWatching()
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
                    .transition(Self.popupTransition)
            }
        }
        .animation(Motion.popupDismiss, value: viewModel.branchPopup.isPresented)
    }

    /// The confirmation of a discard in the Changes panel.
    private var discardCard: some View {
        ZStack {
            if let card = viewModel.changes.discardCard {
                GitDiscardOverlay(viewModel: viewModel.changes, card: card)
                    .transition(Self.popupTransition)
            }
        }
        .animation(Motion.popupDismiss, value: viewModel.changes.discardCard != nil)
    }

    /// The confirmation of Amend in the commit area.
    private var amendCard: some View {
        ZStack {
            if let card = viewModel.commit.amendCard {
                GitAmendOverlay(viewModel: viewModel.commit, card: card)
                    .transition(Self.popupTransition)
            }
        }
        .animation(Motion.popupDismiss, value: viewModel.commit.amendCard != nil)
    }

    private var topCard: some View {
        ZStack(alignment: .top) {
            if let projectSwitcher, isProjectSwitcherPresented {
                ProjectSwitcherOverlay(viewModel: projectSwitcher)
                    .transition(Self.popupTransition)
            } else if viewModel.searchEverywhere.isPresented {
                SearchEverywhereOverlay(viewModel: viewModel.searchEverywhere, icons: viewModel.icons)
                    .transition(Self.popupTransition)
            } else if viewModel.quickOpen.isPresented {
                QuickOpenOverlay(viewModel: viewModel.quickOpen, icons: viewModel.icons)
                    .transition(Self.popupTransition)
            } else if viewModel.goToLine.isPresented {
                GoToLineOverlay(viewModel: viewModel.goToLine)
                    .transition(Self.popupTransition)
            } else if viewModel.commandHistory.isPresented {
                CommandHistoryOverlay(
                    viewModel: viewModel.commandHistory, fontName: viewModel.terminal.appearance.terminalFontName
                )
                .transition(Self.popupTransition)
            }
        }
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
