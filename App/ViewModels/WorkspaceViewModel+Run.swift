import CoreKit
import Foundation

/// The workspace's Run segment (step 47): its tasks run in this workspace's terminal panel, and a problem row opens its
/// file through the same route as Find in Files and a ⌘-clicked terminal link (`open(url:line:column:)`).
extension WorkspaceViewModel {
    static func makeRun(project: Project, services: WorkspaceServices, terminal: TerminalTabsViewModel)
        -> RunPanelViewModel
    {
        RunPanelViewModel(
            projectRoot: project.url, services: services.run, terminal: terminal, logger: services.logger,
            store: services.settings
        )
    }

    /// Wires the Run segment to the tool windows and the editor (called once from `init`).
    func connectRun() {
        run.showTerminal = { [weak self] id in
            self?.focusTerminal(id) // The run's tab takes the keyboard, as ⌘T's does, in the panel or the editor area.
        }
        run.openLocation = { [weak self] url, line, column in
            self?.open(url: url, line: line, column: column)
        }
    }
}
