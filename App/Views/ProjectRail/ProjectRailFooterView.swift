import SwiftUI

/// The rail's footer, pinned under the tiles (project rail spec §1, step A): a 24 pt hairline, then "+" (Open Folder…,
/// the same picker as ⌘O; the project opens in its own window) and the recent projects menu (not-open recents, then
/// Clear Menu), each a 32 × 32 button with the tiles' hover and pressed plates (`ProjectRailFooterButtonStyle`). The
/// spec's Expand button is not part of step A.
struct ProjectRailFooterView: View {
    private static let table = "ProjectRail"

    let viewModel: ProjectRailViewModel
    let errors: WorkspaceErrorReporter?
    @Environment(\.openWindow) private var openWindow
    @Environment(\.dismissWindow) private var dismissWindow
    @State private var isOpenFolderHovered = false
    @State private var isRecentHovered = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.palette) private var palette

    private var presenter: ProjectWindowPresenter {
        ProjectWindowPresenter(openWindow: openWindow, dismissWindow: dismissWindow)
    }

    var body: some View {
        VStack(spacing: Layout.projectRailFooterSpacing) {
            palette.separator
                .frame(width: Layout.projectRailFooterHairlineWidth, height: Layout.hairlineWidth)
                .padding(.bottom, Layout.projectRailFooterHairlineGap - Layout.projectRailFooterSpacing)
            Button {
                Task {
                    await viewModel.openFolder(reportingTo: errors, presenter: presenter)
                }
            } label: {
                Image(systemName: SymbolName.railOpenFolder)
            }
            .buttonStyle(ProjectRailFooterButtonStyle(isHovered: isOpenFolderHovered))
            .onHover { isOpenFolderHovered = $0 }
            .animation(Motion.railHover(reduceMotion: reduceMotion), value: isOpenFolderHovered)
            .help(Text("projectRail.footer.openFolder", tableName: Self.table))
            .accessibilityLabel(Text("projectRail.footer.openFolder", tableName: Self.table))
            recentMenu
        }
        .padding(.bottom, Layout.projectRailBottomPadding)
    }

    private var recentMenu: some View {
        Menu {
            let recents = viewModel.recentProjects
            if recents.isEmpty {
                Text("projectRail.recent.empty", tableName: Self.table)
            }
            ForEach(recents) { item in
                Button(item.name) {
                    Task {
                        await viewModel.openRecent(item, reportingTo: errors, presenter: presenter)
                    }
                }
                .disabled(!item.isAvailable)
            }
            Divider()
            Button {
                viewModel.clearRecents()
            } label: {
                Text("projectRail.recent.clear", tableName: Self.table)
            }
            .disabled(!viewModel.canClearRecents)
        } label: {
            Image(systemName: SymbolName.railRecentProjects)
        }
        .menuStyle(.button)
        .buttonStyle(ProjectRailFooterButtonStyle(isHovered: isRecentHovered))
        .menuIndicator(.hidden)
        .onHover { isRecentHovered = $0 }
        .animation(Motion.railHover(reduceMotion: reduceMotion), value: isRecentHovered)
        .help(Text("projectRail.footer.recent", tableName: Self.table))
        .accessibilityLabel(Text("projectRail.footer.recent", tableName: Self.table))
    }
}
