import SwiftUI

/// One project's views in its window's stack (UX1-01). A window keeps the views of every project it has shown, so a
/// switch rebuilds nothing (the rebuild took about 160 ms in a hosted Debug window, over the 100 ms budget) and each
/// project keeps its scroll positions, selection and layout as they were. Each project is hosted in an AppKit view of
/// its own that is hidden while another project is shown (`ProjectSlotHost`): only the shown project is visible,
/// hit-testable, accessible and on top, has cursor rects, tracking areas and tooltips, and publishes its workspace and
/// terminal to the menus. The window's minimum size is the content's, set here because the hosted content's own frame
/// does not reach the window.
struct ProjectWindowSlot: View {
    let workspace: WorkspaceViewModel
    let isShown: Bool
    @Environment(\.projectRail) private var projectRail
    @Environment(\.uiScale) private var scale

    var body: some View {
        ProjectSlotHost(workspace: workspace, isShown: isShown)
            .ignoresSafeArea()
            .frame(
                minWidth: projectRail?.windowMinWidth(at: scale) ?? scale.length(Layout.windowMinWidth),
                minHeight: scale.length(Layout.windowMinHeight)
            )
            .modifier(WorkspacePublisher(workspace: isShown ? workspace : nil))
            .modifier(TerminalTabsPublisher(terminal: isShown ? workspace.terminal : nil))
    }
}
