import Foundation

/// The project's terminal layout (`TerminalLayoutMode`, ADR 2026-12-04 terminal-layout-mode): in `tabs` every tab the
/// panel would open (⌘T, "+", New AI Session, the Coordinator, a Run task, the restore) opens in the editor strip
/// instead (`openTab`, `+Restore`), and the workspace hides the panel. The mode is per project and remembered in
/// `AppSettings.terminalTabsLayoutProjects` (a panel without a memory, tests and renders, keeps it in memory only).
/// Moving the tabs on a switch is the workspace's (`WorkspaceViewModel+TerminalLayout`).
extension TerminalTabsViewModel {
    /// Whether the terminals are shown as editor tabs (the panel hidden).
    var showsTerminalsAsTabs: Bool {
        layoutMode == .tabs
    }

    /// The mode remembered for `project` in `memory`; `split` without a memory.
    static func storedLayoutMode(for project: URL, memory: TerminalTabsMemory?) -> TerminalLayoutMode {
        guard let memory else {
            return .split
        }
        let projects = memory.store.value(for: AppSettings.terminalTabsLayoutProjects)
        return projects.contains { $0.standardizedFileURL == project.standardizedFileURL } ? .tabs : .split
    }

    /// Sets the mode and remembers it for the project. Moves no tab (the workspace does).
    func setLayoutMode(_ mode: TerminalLayoutMode) {
        guard layoutMode != mode else {
            return
        }
        layoutMode = mode
        guard let memory else {
            return
        }
        var projects = memory.store.value(for: AppSettings.terminalTabsLayoutProjects)
            .filter { $0.standardizedFileURL != projectRoot.standardizedFileURL }
        if mode == .tabs {
            projects.append(projectRoot)
        }
        memory.store.set(projects, for: AppSettings.terminalTabsLayoutProjects)
    }
}
