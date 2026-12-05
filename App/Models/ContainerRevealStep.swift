/// One change to the layout that brings a container on screen, in order.
enum ContainerRevealStep: Sendable, Equatable {
    /// Leaves the maximize (the layout it replaced comes back).
    case restoreLayout
    case showTerminalPanel
    case showSidebar(SidebarTab)
}
