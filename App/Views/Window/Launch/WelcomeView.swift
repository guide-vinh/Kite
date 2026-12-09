import AppKit
import SwiftUI

/// The Welcome window's content (Floating Glass spec §2, handoff item 11), 740 × 460 under a hidden title bar, on the
/// glass shell (`ShellGlassBackground`, with the glow): the 424 pt brand column (app icon, app name, the subtitle, the
/// version, Open Folder… with its ⌘O key cap and the drop hint) beside the recent projects as a floating card. A folder
/// dropped anywhere on the window opens through the same path as Open Folder… (`ProjectPickerViewModel.openDropped`);
/// while one is dragged over the window an accent ring shows it will be accepted. Open errors show in the banner at
/// the top of the brand column.
struct WelcomeView: View {
    let viewModel: ProjectPickerViewModel
    /// Only the glass shell shows (TERMS: under the launch's Terms & Conditions sheet, so nothing of the Welcome screen
    /// shows beside the sheet; LIVE018 saw the app name's first letter at its leading edge).
    let isContentHidden: Bool
    @State private var isDropTargeted: Bool
    @Environment(\.uiScale) private var scale
    @Environment(\.openWindow) private var openWindow
    @Environment(\.dismissWindow) private var dismissWindow
    @Environment(\.projectWindowRouter) private var router
    @Environment(\.palette) private var palette
    @Environment(\.coordinatorIntro) private var coordinatorIntro

    /// - Parameter showsDropRing: starts with the drop ring shown, as while a folder is dragged over the window
    ///   (renders only; a drag sets it).
    init(viewModel: ProjectPickerViewModel, isContentHidden: Bool = false, showsDropRing: Bool = false) {
        self.viewModel = viewModel
        self.isContentHidden = isContentHidden
        _isDropTargeted = State(initialValue: showsDropRing)
    }

    private var presenter: ProjectWindowPresenter {
        ProjectWindowPresenter(openWindow: openWindow, dismissWindow: dismissWindow, router: router)
    }

    var body: some View {
        HStack(spacing: 0) {
            WelcomeBrandColumn(viewModel: viewModel, openFolder: openFolder)
                .frame(width: scale.length(Layout.welcomeBrandColumnWidth))
            recentsCard
                .padding([.top, .bottom, .trailing], Layout.panelGutter)
        }
        .opacity(isContentHidden ? 0 : 1)
        .accessibilityHidden(isContentHidden)
        .allowsHitTesting(!isContentHidden)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .ignoresSafeArea() // Under the transparent title bar: the card starts 8 pt below the window's top edge.
        .background(alignment: .top) {
            // The title band over the glass acts as the title bar (`TitlebarDoubleClickMonitor` reads the action at
            // the click); over bare SwiftUI content AppKit ran the action it read at launch (TITLEZOOM5).
            WindowDragStrip()
                .frame(height: Layout.titlebarHeightWithoutToolbar)
        }
        .background {
            ShellGlassBackground()
                .ignoresSafeArea()
        }
        .background {
            if let coordinatorIntro {
                CoordinatorIntroDialogs(intro: coordinatorIntro, window: .welcome) // HUBINTRO
            }
        }
        .overlay {
            if isDropTargeted {
                RoundedRectangle(cornerRadius: Layout.Radius.panel, style: .continuous)
                    .strokeBorder(palette.accent, lineWidth: Layout.welcomeDropRingWidth)
                    .ignoresSafeArea()
                    .allowsHitTesting(false)
            }
        }
        .dropDestination(for: URL.self) { urls, _ in
            openDropped(urls)
        } isTargeted: { targeted in
            isDropTargeted = targeted
        }
        .task(id: viewModel.recentURLs) {
            await viewModel.refreshAvailability()
        }
    }

    private var recentsCard: some View {
        WelcomeRecentsCard(viewModel: viewModel) { item in
            Task {
                if let project = await viewModel.openRecent(item, reportingTo: nil) {
                    presenter.present(project)
                }
            }
        }
        .frame(width: scale.length(Layout.welcomeRecentsWidth))
        .frame(maxHeight: .infinity)
    }

    private func openFolder() {
        Task {
            if let project = await viewModel.openFolderFromPicker(reportingTo: nil) {
                presenter.present(project)
            }
        }
    }

    /// Accepts the drop when it holds a file URL; the folder check and its error happen in the open path.
    private func openDropped(_ urls: [URL]) -> Bool {
        guard FolderDrop.candidate(from: urls) != nil else {
            return false
        }
        Task {
            if let project = await viewModel.openDropped(urls).project {
                presenter.present(project)
            }
        }
        return true
    }
}
