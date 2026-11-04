import SwiftUI

/// The collapsed project rail (project rail spec §1): one tile per open project in rail order, scrolling when they do
/// not fit, with the footer ("+" and recent projects) pinned at the bottom. `current` is this window's project (the
/// active tile). Starts the app-wide terminal poll when it appears (so never before the first project window).
///
/// The tiles sit in a plain stack while they fit and in a scroll view only when they overflow (`ViewThatFits`): a
/// scroll view in the split view's sidebar column rendered blank in the hosted window captures (brief 28 report). The
/// scroll view's top and bottom 8 pt fade out (spec §2, overflow).
struct ProjectRailView: View {
    let viewModel: ProjectRailViewModel
    let current: URL
    /// Where Open Folder / recent errors go: this window's banner.
    let errors: WorkspaceErrorReporter?

    var body: some View {
        VStack(spacing: 0) {
            ViewThatFits(in: .vertical) {
                VStack(spacing: 0) {
                    tiles
                    Spacer(minLength: 0)
                }
                ScrollView(.vertical) {
                    tiles
                }
                .scrollIndicators(.never)
                .mask { ProjectRailScrollFade() }
            }
            ProjectRailFooterView(viewModel: viewModel, errors: errors)
        }
        .accessibilityElement(children: .contain)
        .accessibilityLabel(Text("projectRail.label", tableName: "ProjectRail"))
        .task {
            viewModel.startPolling()
        }
    }

    private var tiles: some View {
        VStack(spacing: Layout.projectRailTileGap) {
            ForEach(viewModel.items) { item in
                ProjectRailTileView(viewModel: viewModel, item: item, current: current)
            }
        }
        .padding(.top, Layout.projectRailTopPadding)
        .padding(.bottom, Layout.projectRailBottomPadding)
    }
}
