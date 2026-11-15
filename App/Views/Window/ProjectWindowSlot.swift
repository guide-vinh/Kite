import SwiftUI

/// One project's views in its window's stack (UX1-01). A window keeps the views of every project it has shown, so a
/// switch rebuilds nothing (the rebuild took about 160 ms in a hosted Debug window, over the 100 ms budget) and each
/// project keeps its scroll positions, selection and layout as they were. Only the shown project is visible,
/// hit-testable, accessible and on top, and only it publishes its workspace and terminal to the menus. The content
/// itself does not depend on whether it is shown, so a switch re-evaluates neither project's views; what is left is
/// SwiftUI updating the platform views under the opacity flip (`ProjectSwitchCostTests`).
struct ProjectWindowSlot: View {
    let workspace: WorkspaceViewModel
    let isShown: Bool

    var body: some View {
        ProjectWindowContent(viewModel: workspace, standsAlone: false)
            .modifier(WorkspacePublisher(workspace: isShown ? workspace : nil))
            .modifier(TerminalTabsPublisher(terminal: isShown ? workspace.terminal : nil))
            .opacity(isShown ? Layout.fullOpacity : Layout.hiddenOpacity)
            .allowsHitTesting(isShown)
            .accessibilityHidden(!isShown)
    }
}
