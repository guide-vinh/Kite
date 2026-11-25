import SwiftUI

extension EnvironmentValues {
    /// The app-wide project rail, set by each project window (`ProjectWindowView`); `nil` draws no rail (previews and
    /// tests that render a workspace on its own).
    @Entry var projectRail: ProjectRailViewModel?
    /// The rail is drawn collapsed in this window whatever `ProjectRailViewModel.isExpanded` says, and without its
    /// Expand / Collapse control: set while the window's terminal is maximized (`ProjectRailSidebar`). The app-wide
    /// setting is left alone, so restoring brings the rail back as it was, and other windows are unaffected.
    @Entry var projectRailForcesCollapsed = false
    /// How the rail shows linked worktrees (G5-C phase 1 design call; an internal switch the renders set, not a user
    /// setting).
    @Entry var projectRailWorktreeStyle = ProjectRailWorktreeStyle.ownTiles
}
