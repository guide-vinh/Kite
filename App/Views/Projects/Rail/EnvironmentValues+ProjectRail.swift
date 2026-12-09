import SwiftUI

extension EnvironmentValues {
    /// The app-wide project rail, set by each project window (`ProjectWindowView`); `nil` draws no rail (previews and
    /// tests that render a workspace on its own).
    @Entry var projectRail: ProjectRailViewModel?
    /// The rail is drawn collapsed in this window whatever `ProjectRailViewModel.isExpanded` says, and without its
    /// Expand / Collapse control: set while the window's terminal is maximized (`ProjectRailSidebar`). The app-wide
    /// setting is left alone, so restoring brings the rail back as it was, and other windows are unaffected.
    @Entry var projectRailForcesCollapsed = false
    /// The projects' own app icons (`ProjectIconStore`), set on every window by `KiteApp`; `nil` (previews, most
    /// tests): avatars show their initials.
    @Entry var projectIcons: ProjectIconStore?
}
