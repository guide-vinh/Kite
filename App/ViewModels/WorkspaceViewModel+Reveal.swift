import Foundation

/// The workspace's side of `ContainerReveal` (ADR 2026-12-05 reveal-the-host-container): the host of a terminal, and
/// bringing a container on screen in the project's terminal layout before an action shows something in it.
extension WorkspaceViewModel {
    /// The window's layout as `ContainerReveal` reads it.
    var containerLayout: ContainerLayout {
        toolWindows.containerLayout(showsTerminalsAsTabs: terminal.showsTerminalsAsTabs)
    }

    /// Brings `container` on screen; `false` when the project's terminal layout cannot show it.
    @discardableResult
    func reveal(_ container: WindowContainer) -> Bool {
        toolWindows.reveal(container, showsTerminalsAsTabs: terminal.showsTerminalsAsTabs)
    }

    /// The container that shows terminal `id`; `nil` when no such tab.
    func host(ofTerminal id: UUID) -> WindowContainer? {
        terminal.tabs.first { $0.id == id }.map { ContainerReveal.terminalHost(isInEditorArea: $0.isInEditorArea) }
    }

    /// Whether terminal `id`'s host is on screen (`false` for an unknown tab).
    func isHostShown(ofTerminal id: UUID) -> Bool {
        host(ofTerminal: id).map { ContainerReveal.isShown($0, in: containerLayout) } ?? false
    }
}
