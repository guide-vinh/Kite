import SwiftUI

extension EnvironmentValues {
    /// The project whose closed-tab list the tab strips' Reopen Closed Tab item uses (REOPENTAB,
    /// `ReopenClosedTabMenuItem`); set by `ProjectWindowContent`, `nil` in renders and outside a project window.
    @Entry var reopenClosedTabWorkspace: WorkspaceViewModel?
}
