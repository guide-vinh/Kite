import SwiftUI

/// The Floating Glass shell's rail column (when the window has a rail, `\.projectRail`) before `content` (the sidebar |
/// main split view): the rail is its own column of the shell, outside the split view, so it stays visible whether the
/// sidebar column is shown or hidden. It starts under the title row (the traffic lights stay where they are, over the
/// shell's glass) and runs to the bottom, with a hairline on its right edge. The content's top rows learn that they
/// start the rail's column width further right (`\.titlebarGeometry`), so the project name stays after the zoom
/// button. The column follows the rail's state (52 or 212 pt plus the hairline), animated unless Reduce Motion is on.
/// Without a rail it is the content alone.
struct ProjectRailSidebar<Content: View>: View {
    let workspace: WorkspaceViewModel
    @ViewBuilder let content: Content
    @Environment(\.projectRail) private var rail
    @Environment(\.titlebarGeometry) private var titlebarGeometry
    @Environment(\.palette) private var palette
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        if let rail {
            HStack(spacing: 0) {
                railColumn(rail)
                content
                    .environment(\.titlebarGeometry, contentGeometry(rail))
            }
            .animation(Motion.railExpand(reduceMotion: reduceMotion), value: rail.isExpanded)
        } else {
            content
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

    /// The window geometry as seen from the content, which starts after the rail column.
    private func contentGeometry(_ rail: ProjectRailViewModel) -> TitlebarGeometry {
        TitlebarGeometry(
            rowHeight: titlebarGeometry.rowHeight,
            leadingInset: max(
                Layout.projectRailSidebarMinimumLeadingInset,
                titlebarGeometry.leadingInset - rail.columnWidth
            )
        )
    }
}
