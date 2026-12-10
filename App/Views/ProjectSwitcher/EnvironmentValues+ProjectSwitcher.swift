import SwiftUI

extension EnvironmentValues {
    /// The app-wide project quick switcher, set by each project window (`ProjectWindowView`); `nil` shows no card
    /// (previews and tests that render a workspace on its own).
    @Entry var projectSwitcher: ProjectSwitcherViewModel?
}
