import Foundation

/// Applies `ContainerReveal` (ADR 2026-12-05 reveal-the-host-container): an action brings the container that hosts
/// what it shows on screen before it acts, writing only what the steps change. Focus is left to the caller.
extension ToolWindowsViewModel {
    /// The window's layout as `ContainerReveal` reads it; `showsTerminalsAsTabs` is the project's terminal layout.
    func containerLayout(showsTerminalsAsTabs: Bool) -> ContainerLayout {
        ContainerLayout(
            maximizedPane: maximizeSnapshot?.pane,
            isSidebarVisible: isSidebarVisible,
            sidebarTab: sidebarTab,
            isTerminalVisible: isTerminalVisible,
            showsTerminalsAsTabs: showsTerminalsAsTabs
        )
    }

    /// Whether `container` is on screen.
    func isShown(_ container: WindowContainer, showsTerminalsAsTabs: Bool) -> Bool {
        ContainerReveal.isShown(container, in: containerLayout(showsTerminalsAsTabs: showsTerminalsAsTabs))
    }

    /// Brings `container` on screen; `false` when this mode cannot show it (the panel in Tabs layout).
    @discardableResult
    func reveal(_ container: WindowContainer, showsTerminalsAsTabs: Bool) -> Bool {
        let layout = containerLayout(showsTerminalsAsTabs: showsTerminalsAsTabs)
        guard let steps = ContainerReveal.steps(toShow: container, in: layout) else {
            return false
        }
        for step in steps {
            switch step {
            case .restoreLayout: restoreLayout(restoringFocus: false)
            case .showTerminalPanel: show(.terminal)
            case let .showSidebar(tab): show(ToolWindow(sidebarTab: tab))
            }
        }
        return true
    }
}
