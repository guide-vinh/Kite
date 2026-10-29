import Foundation
import Observation

/// State of the workspace window for one opened project.
@MainActor
@Observable
final class WorkspaceViewModel {
    let project: Project
    /// Pane sizes; shared by all workspaces because they are app-wide settings.
    let layout: WorkspaceLayoutViewModel
    /// The terminal tabs of this workspace's bottom panel.
    let terminal: TerminalTabsViewModel

    init(project: Project, layout: WorkspaceLayoutViewModel, terminal: TerminalTabsViewModel) {
        self.project = project
        self.layout = layout
        self.terminal = terminal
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

    /// The workspace is going away (another project opened, or the app terminates): saves pane sizes and ends
    /// every terminal session.
    func close() {
        saveLayout()
        terminal.terminateAll()
    }
}
