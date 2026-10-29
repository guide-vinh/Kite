import Foundation
import Observation

/// State of the workspace window for one opened project.
@MainActor
@Observable
final class WorkspaceViewModel {
    let project: Project
    /// Pane sizes; shared by all workspaces because they are app-wide settings.
    let layout: WorkspaceLayoutViewModel

    init(project: Project, layout: WorkspaceLayoutViewModel) {
        self.project = project
        self.layout = layout
    }

    var projectName: String {
        project.name
    }

    var projectPath: String {
        project.displayPath
    }

    /// Writes pending pane sizes; called when the workspace disappears or the app terminates.
    func saveLayout() {
        layout.saveNow()
    }
}
