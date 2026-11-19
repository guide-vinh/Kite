import Foundation

/// The maximized terminal header's bell button for the window's active project (`TerminalBellJump`).
extension ProjectWindowHooks {
    /// The button while the active project's terminal is maximized and another project of this window has a bell
    /// mark; `nil` otherwise. Clicking it goes the rail tile's way (`rail.switchTo`, through the rail's switcher, which
    /// makes the project active in its window); without a rail, it makes the project active here directly.
    /// The header draws it only in a window without a rail (`TerminalBellJump.shown`): the rail's tile shows the bell.
    func maximizedBell(rail: ProjectRailViewModel?) -> TerminalBellJump? {
        let active = windows.activeProject(in: id)
        let byURL = Dictionary(workspaces.map { ($0.project.url, $0) }, uniquingKeysWith: { first, _ in first })
        let target = TerminalBellJump.target(
            isMaximized: active.flatMap { byURL[$0] }?.toolWindows.isTerminalMaximized ?? false,
            active: active,
            windowProjects: workspaces.map(\.project.url),
            hasBellMark: { url in byURL[url]?.terminal.tabs.contains { $0.bell.isMarked } ?? false }
        )
        guard let target, let active, let workspace = byURL[target] else {
            return nil
        }
        let (id, windows) = (id, windows)
        return TerminalBellJump(project: target, projectName: workspace.projectName) { @MainActor in
            if let rail {
                rail.switchTo(target, from: active)
            } else {
                windows.activate(target, in: id)
            }
        }
    }
}
