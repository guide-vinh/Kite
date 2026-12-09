import SwiftUI

/// The Floating Glass shell's rail column (when the window has a rail, `\.projectRail`) before `content` (the sidebar |
/// main split view): the rail is its own column of the shell, outside the split view, so it stays visible whether the
/// sidebar column is shown or hidden. It starts under the title row (the traffic lights stay where they are, over the
/// shell's glass) and runs to the bottom, with no fill and no edge: it sits on the shell (`ShellGlassBackground`). The
/// content's top rows learn that they start the rail's column width further right (`\.titlebarGeometry`), so the
/// project name stays after the zoom button. The column follows the rail's state (52 or 212 pt), animated unless
/// Reduce Motion is on. Without a rail it is the content alone. While the window's terminal is maximized the rail
/// stays, drawn collapsed (`\.projectRailForcesCollapsed`), so its tiles still switch projects and show their bells.
struct ProjectRailSidebar<Content: View>: View {
    let workspace: WorkspaceViewModel
    @ViewBuilder let content: Content
    @Environment(\.projectRail) private var rail
    @Environment(\.titlebarGeometry) private var titlebarGeometry
    @Environment(\.uiScale) private var scale
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.projectSwitcher) private var projectSwitcher
    @Environment(\.openWindow) private var openWindow
    @Environment(\.dismissWindow) private var dismissWindow
    @Environment(\.projectWindowRouter) private var router

    var body: some View {
        if let rail {
            HStack(spacing: 0) {
                railColumn(rail)
                    .environment(\.projectRailForcesCollapsed, forcesCollapsed)
                content
                    .environment(\.titlebarGeometry, contentGeometry(rail))
            }
            .animation(Motion.railExpand(reduceMotion: reduceMotion), value: rail.isExpanded)
        } else {
            content
        }
    }

    /// A maximized terminal (the panel or the editor area) keeps the rail collapsed in this window.
    private var forcesCollapsed: Bool {
        workspace.toolWindows.isMaximized
    }

    private func railColumn(_ rail: ProjectRailViewModel) -> some View {
        VStack(spacing: 0) {
            WindowDragStrip() // The traffic lights' row, as the sidebar's (`SidebarHeaderView`).
                .frame(height: titlebarGeometry.rowHeight)
            ProjectRailView(
                viewModel: rail, current: workspace.project.url, errors: workspace.errors,
                showAllProjects: showAllProjects
            )
            .frame(width: rail.railWidth(at: scale, forcedCollapsed: forcesCollapsed))
            .takesFirstClick() // UX1-12: its tiles are buttons, which already do; also the rest of the rail.
        }
        .frame(width: rail.columnWidth(at: scale, forcedCollapsed: forcesCollapsed))
        .frame(maxHeight: .infinity)
        .ignoresSafeArea(edges: .top)
    }

    /// The overflowing rail's "+N": the project switcher in this window, which lists every open project (UX2-16).
    /// Through ⌃⌘P's checks (`ProjectSwitcherOpener`, review A m5): not over a sheet or a modal window, not while the
    /// branch popup's git runs; it never closes an open switcher.
    private func showAllProjects() {
        guard let projectSwitcher else {
            return
        }
        ProjectSwitcherOpener(
            switcher: projectSwitcher, keyWindow: { NSApp.keyWindow }, modalWindow: { NSApp.modalWindow }
        ).present(
            in: workspace,
            presenter: ProjectWindowPresenter(openWindow: openWindow, dismissWindow: dismissWindow, router: router)
        )
    }

    /// The window geometry as seen from the content, which starts after the rail column.
    private func contentGeometry(_ rail: ProjectRailViewModel) -> TitlebarGeometry {
        let column = rail.columnWidth(at: scale, forcedCollapsed: forcesCollapsed)
        return TitlebarGeometry(
            rowHeight: titlebarGeometry.rowHeight,
            leadingInset: max(
                scale.length(Layout.projectRailSidebarMinimumLeadingInset),
                titlebarGeometry.leadingInset - column
            ),
            buttonsLeadingEdge: titlebarGeometry.buttonsLeadingEdge - column,
            buttonsTrailingEdge: titlebarGeometry.buttonsTrailingEdge - column
        )
    }
}
