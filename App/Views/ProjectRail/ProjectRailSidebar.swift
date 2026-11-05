import SwiftUI

/// The Floating Glass shell's rail column (when the window has a rail, `\.projectRail`) before `content` (the sidebar |
/// main split view): the rail is its own column of the shell, outside the split view, so it stays visible whether the
/// sidebar column is shown or hidden. It starts under the title row (the traffic lights stay where they are, over the
/// shell's glass) and runs to the bottom, with a hairline on its right edge. The content's top rows learn that they
/// start `Layout.projectRailColumnWidth` further right (`\.titlebarGeometry`), so the project name stays after the
/// zoom button. Without a rail it is the content alone.
struct ProjectRailSidebar<Content: View>: View {
    let workspace: WorkspaceViewModel
    @ViewBuilder let content: Content
    @Environment(\.projectRail) private var rail
    @Environment(\.titlebarGeometry) private var titlebarGeometry
    @Environment(\.palette) private var palette

    var body: some View {
        if let rail {
            HStack(spacing: 0) {
                railColumn(rail)
                content
                    .environment(\.titlebarGeometry, contentGeometry)
            }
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
                    .frame(width: Layout.projectRailWidth)
                    .background(palette.railBackground)
                palette.separator
                    .frame(width: Layout.projectRailHairlineWidth)
            }
        }
        .frame(width: Layout.projectRailColumnWidth)
        .frame(maxHeight: .infinity)
        .background {
            SidebarBackground()
                .ignoresSafeArea()
        }
        .ignoresSafeArea(edges: .top)
    }

    /// The window geometry as seen from the content, which starts after the rail column.
    private var contentGeometry: TitlebarGeometry {
        TitlebarGeometry(
            rowHeight: titlebarGeometry.rowHeight,
            leadingInset: max(0, titlebarGeometry.leadingInset - Layout.projectRailColumnWidth)
        )
    }
}
