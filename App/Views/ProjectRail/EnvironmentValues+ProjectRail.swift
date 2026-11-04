import SwiftUI

extension EnvironmentValues {
    /// The app-wide project rail, set by each project window (`ProjectWindowView`); `nil` draws no rail (previews and
    /// tests that render a workspace on its own).
    @Entry var projectRail: ProjectRailViewModel?
}
