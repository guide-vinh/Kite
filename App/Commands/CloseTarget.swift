import AppKit

/// What the ⌘W item (`CloseCommands`) and the ⌘W key monitor (`CloseKeyMonitor`) act on: the terminal tabs and the
/// workspace of the window in front. Both ask it for the route (`CloseCommandRouter`) and perform it, so the menu item
/// and the key always close the same thing.
@MainActor
struct CloseTarget {
    let terminal: TerminalTabsViewModel?
    let workspace: WorkspaceViewModel?

    /// The route now: read at the moment of the action, so a stale menu label never closes the wrong thing.
    var route: CloseCommandRouter.Route {
        CloseCommandRouter.route(
            terminalFocused: terminal?.isTerminalFocused ?? false,
            hasTerminalTabs: !(terminal?.tabs.isEmpty ?? true),
            editorFocused: workspace?.editorTabs.isEditorFocused ?? false,
            hasEditorTab: workspace?.editorTabs.activeTab != nil,
            isProjectWindowFront: isProjectWindowFront,
            hasWindow: (NSApp.keyWindow ?? NSApp.mainWindow) != nil
        )
    }

    /// Asked of the key window itself, so Settings, a sheet or a popover in front never reach the tabs behind them.
    private var isProjectWindowFront: Bool {
        workspace?.isFrontForCloseCommand(keyWindow: NSApp.keyWindow.map(ObjectIdentifier.init)) ?? false
    }

    /// Performs `route`: a tab closes through its view model (which asks first about a running program or unsaved
    /// text); the window closes through `performClose(_:)` in the responder chain, exactly what the system item does.
    func perform(_ route: CloseCommandRouter.Route) {
        switch route {
        case .closeTerminalTab:
            terminal?.requestCloseSelectedTab()
        case .closeEditorTab:
            guard let editorTabs = workspace?.editorTabs else { return }
            let focusingNext = editorTabs
                .isEditorFocused // Read before the tab goes, and any prompt takes the keyboard.
            Task {
                await editorTabs.closeActive(focusingNext: focusingNext) // A dirty tab asks first; Cancel keeps it.
            }
        case .closeWindow:
            NSApp.sendAction(#selector(NSWindow.performClose(_:)), to: nil, from: nil)
        case .none:
            break // No window: the item is disabled; nothing to close if it is invoked anyway.
        }
    }
}
