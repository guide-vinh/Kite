/// The one rule of the hidden-container class (ADR 2026-12-05 reveal-the-host-container, CROSSMODE F6, F8, F9, F11 to
/// F13): an action that shows something first brings the container that hosts it on screen, changing as little of the
/// layout as it can, or routes it to a container that is shown. Pure: the view models apply the steps.
///
/// - The editor area is hidden only by Maximize Terminal; the editor area's own maximize shows it (a file opened then
///   opens in it, the sidebar stays hidden).
/// - The terminal panel cannot be shown in Tabs layout: its terminals are editor tabs, so the host is the editor area
///   (`terminalHost`). Otherwise it is hidden when closed or when the editor area is maximized.
/// - A sidebar segment is hidden by any maximize, by a collapsed column and by another segment.
enum ContainerReveal {
    /// Whether `container` is on screen in `layout`.
    static func isShown(_ container: WindowContainer, in layout: ContainerLayout) -> Bool {
        switch container {
        case .editorArea:
            return layout.maximizedPane != .terminal
        case .terminalPanel:
            guard !layout.showsTerminalsAsTabs else {
                return false
            }
            return layout.maximizedPane == .terminal || (layout.maximizedPane == nil && layout.isTerminalVisible)
        case let .sidebar(tab):
            return layout.maximizedPane == nil && layout.isSidebarVisible && layout.sidebarTab == tab
        }
    }

    /// The steps that bring `container` on screen: none when it is shown; `nil` when this mode cannot show it (the
    /// terminal panel in Tabs layout), so the caller routes to another host.
    static func steps(toShow container: WindowContainer, in layout: ContainerLayout) -> [ContainerRevealStep]? {
        guard !isShown(container, in: layout) else {
            return []
        }
        let restore: [ContainerRevealStep] = layout.maximizedPane == nil ? [] : [.restoreLayout]
        switch container {
        case .editorArea:
            return restore
        case .terminalPanel:
            return layout.showsTerminalsAsTabs ? nil : restore + [.showTerminalPanel]
        case let .sidebar(tab):
            return restore + [.showSidebar(tab)]
        }
    }

    /// The container that shows a terminal: the editor area for an editor-area terminal (every terminal in Tabs
    /// layout), else the panel.
    static func terminalHost(isInEditorArea: Bool) -> WindowContainer {
        isInEditorArea ? .editorArea : .terminalPanel
    }

    /// The pane Maximize Terminal shows alone: the host of the acting terminal (`actingInEditorArea`; `nil` without
    /// one: in Tabs layout the editor area, else the panel). An editor-area terminal is maximized with the editor area.
    static func maximizeTarget(actingInEditorArea: Bool?, layout: ContainerLayout) -> MaximizedPane {
        let inEditorArea = actingInEditorArea ?? layout.showsTerminalsAsTabs
        return terminalHost(isInEditorArea: inEditorArea) == .editorArea ? .editor : .terminal
    }

    /// The host of the window's messages that belong to no pane (the error banner): the editor area while it is shown,
    /// else the panel shown alone.
    static func messageHost(in layout: ContainerLayout) -> WindowContainer {
        isShown(.editorArea, in: layout) ? .editorArea : .terminalPanel
    }

    /// The host of the terminals' notices (fallback environment, AI session, Coordinator hint): the panel, else in Tabs
    /// layout the editor area, once, over its focused pane whatever tab is active there (CROSSMODE F7: they were drawn
    /// only over an active terminal, so a notice with a file tab active never showed, and twice with two panes).
    static func terminalNoticesHost(in layout: ContainerLayout) -> WindowContainer {
        layout.showsTerminalsAsTabs ? .editorArea : .terminalPanel
    }
}
