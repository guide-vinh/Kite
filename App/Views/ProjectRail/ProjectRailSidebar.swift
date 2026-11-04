import SwiftUI

/// The sidebar column's content with the project rail on its leading side (when the window has a rail,
/// `\.projectRail`): the rail starts under the title row (the traffic lights stay where they are, over the sidebar
/// surface) and runs to the bottom, with a hairline on its right edge; the sidebar follows unchanged. The sidebar's top
/// row learns that it starts the rail's column width further right (`\.titlebarGeometry`), so the project name stays
/// after the zoom button. The column follows the rail's state (52 or 212 pt plus the hairline), animated unless Reduce
/// Motion is on. Without a rail it is the sidebar alone.
struct ProjectRailSidebar<Sidebar: View>: View {
    let workspace: WorkspaceViewModel
    @ViewBuilder let sidebar: Sidebar
    @Environment(\.projectRail) private var rail
    @Environment(\.titlebarGeometry) private var titlebarGeometry
    @Environment(\.palette) private var palette
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        if let rail {
            HStack(spacing: 0) {
                railColumn(rail)
                sidebar
                    .environment(\.titlebarGeometry, sidebarGeometry(rail))
            }
            .animation(Motion.railExpand(reduceMotion: reduceMotion), value: rail.isExpanded)
        } else {
            sidebar
        }
    }

    private func railColumn(_ rail: ProjectRailViewModel) -> some View {
        VStack(spacing: 0) {
            Color.clear
                .frame(height: titlebarGeometry.rowHeight)
            HStack(spacing: 0) {
                ProjectRailView(viewModel: rail, current: workspace.project.url, errors: workspace.errors)
                    .frame(width: rail.railWidth)
                    .background(palette.railBackground)
                palette.separator
                    .frame(width: Layout.projectRailHairlineWidth)
            }
        }
        .frame(width: rail.columnWidth)
        .frame(maxHeight: .infinity)
        .background {
            SidebarBackground()
                .ignoresSafeArea()
        }
        .ignoresSafeArea(edges: .top)
    }

    /// The window geometry as seen from the sidebar, which starts after the rail column.
    private func sidebarGeometry(_ rail: ProjectRailViewModel) -> TitlebarGeometry {
        TitlebarGeometry(
            rowHeight: titlebarGeometry.rowHeight,
            leadingInset: max(
                Layout.projectRailSidebarMinimumLeadingInset,
                titlebarGeometry.leadingInset - rail.columnWidth
            )
        )
    }
}
