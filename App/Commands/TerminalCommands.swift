import AppKit
import SwiftUI

/// Terminal menu items: New Terminal Tab (⌘T), New Terminal in Editor Area and Move Terminal Tab to Editor Area / to
/// Panel (⌃⌘T, TERMTAB), New AI Session (⇧⌘T), New AI Session in New Worktree… (⌃⇧⌘T, G5),
/// Resume AI Session… (⌃⌥⌘T, G4), Resume All AI Sessions (⌃⌥⇧⌘T, AUTORESUME), Send to Coordinator… (⌃⌥⌘H, G9),
/// Rename Terminal Tab… (no shortcut, FR-TERM-17), Command History… (⇧⌘H) and Clear Command History… (asks first;
/// FR-TERM-21), and the single ⌘W item.
///
/// Shortcut conflicts with system items (documented here and in `docs/slp/reports/07c-terminal-ui.md`):
/// - ⌘W is the system File > Close (window) shortcut. Two items with the same key equivalent would compete. On macOS 27
///   a `CommandGroup(replacing: .saveItem)` item is never added to the menu and the system Close keeps ⌘W (FIXBASICS:
///   ⌘W in an editor or a terminal closed the window). So the ⌘W item sits after New Item, where SwiftUI takes the key
///   away from the system Close (which stays, without a key, as Close and its ⌥ alternate Close All). ONE item whose
///   action `CloseCommandRouter` decides: close the terminal tab while a terminal view has keyboard focus, the active editor
///   tab while an editor has keyboard focus (`EditorTabsViewModel.isEditorFocused`) or the keyboard is outside both
///   and the project window is in front, otherwise send `performClose(_:)` through the responder chain, exactly what
///   the system item does. With no key or main window
///   the item is disabled (`.none`), like the system item. `hasWindow` is read when SwiftUI re-evaluates this body
///   (e.g. when the focused scene value changes) and again at click time.
/// - ⌘T is the system Show Tab Bar / New Tab shortcut only for windows with automatic tabbing; project windows
///   disallow tabbing (`ProjectWindowObserverView`) and Welcome is a single `Window` scene, so ⌘T is free and opens
///   a terminal tab in the key project window.
/// Both items act on the key window: `\.terminalTabs` is published per project window. Closing a project window
/// ends that window's terminal sessions only (`WorkspaceRegistry.close(_:)`).
struct TerminalCommands: Commands {
    /// The current keymap (`KeymapSettingsViewModel.keymap`, passed by value so a new preset is a new input and SwiftUI
    /// rebuilds the items' key equivalents).
    let keymap: Keymap
    /// New AI Session in New Worktree… (G5).
    let worktrees: WorktreeActions
    /// Where the new worktree's project opens (`ProjectWindowPresenter`).
    let router: ProjectWindowRouter
    /// Send to Coordinator… (G9).
    let handoff: HubHandoffViewModel
    @FocusedValue(\.terminalTabs) private var terminal: TerminalTabsViewModel?
    @FocusedValue(\.workspace) private var workspace: WorkspaceViewModel?
    @Environment(\.openWindow) private var openWindow
    @Environment(\.dismissWindow) private var dismissWindow

    var body: some Commands {
        CommandGroup(after: .newItem) {
            Button {
                terminal?.newTab()
            } label: {
                Text("terminal.menu.newTab", tableName: "Terminal")
            }
            .keyboardShortcut(keymap.shortcut(for: .newTerminalTab))
            .disabled(!(terminal?.canCreateTab ?? false))
            Button {
                terminal?.newAISession()
            } label: {
                Text("terminal.menu.newAISession", tableName: "Terminal")
            }
            .keyboardShortcut(keymap.shortcut(for: .newAISession))
            .disabled(!Self.isNewAISessionEnabled(terminal))
            newAISessionInWorktree
            Button {
                Task { await terminal?.resumeAISession() }
            } label: {
                Text("terminal.menu.resumeAISession", tableName: "Terminal")
            }
            .keyboardShortcut(keymap.shortcut(for: .resumeAISession))
            .disabled(!(terminal?.canResumeAISession ?? false))
            Button {
                Task { await terminal?.resumeAll() }
            } label: {
                Text("terminal.menu.resumeAllAISessions", tableName: "Terminal")
            }
            .keyboardShortcut(keymap.shortcut(for: .resumeAllAISessions))
            .disabled(!(terminal?.canResumeAll ?? false))
            sendToCoordinator
            Button {
                workspace?.newTerminalInEditorArea()
            } label: {
                Text("terminal.menu.newTabInEditorArea", tableName: "Terminal")
            }
            .disabled(!(workspace?.terminal.canCreateTab ?? false))
            moveTerminalTab
            Button {
                terminal?.beginRenameSelectedTab()
            } label: {
                Text("terminal.menu.renameTab", tableName: "Terminal")
            }
            .disabled(!(terminal?.canRenameSelectedTab ?? false))
            Button {
                workspace?.showCommandHistory()
            } label: {
                Text("terminal.menu.commandHistory", tableName: "Terminal")
            }
            .keyboardShortcut(keymap.shortcut(for: .showCommandHistory))
            .disabled(workspace == nil)
            Button {
                workspace?.commandHistory.requestClear()
            } label: {
                Text("terminal.menu.clearCommandHistory", tableName: "Terminal")
            }
            .disabled(workspace == nil)
        }
        CommandGroup(after: .newItem) {
            Button {
                performClose()
            } label: {
                closeLabel
            }
            .keyboardShortcut(keymap.shortcut(for: .closeTerminalTab))
            .disabled(route == CloseCommandRouter.Route.none)
        }
    }

    /// File → New AI Session: enabled when the key window's terminal can open a tab and no tool check is running (brief
    /// 41 B3), so ⇧⌘T does nothing during the check, as with any disabled item.
    static func isNewAISessionEnabled(_ terminal: TerminalTabsViewModel?) -> Bool {
        terminal?.canStartAISession ?? false
    }

    /// Send to Coordinator…'s tab: the window's acting tab (`TerminalTabsViewModel.actingTabID`: the terminal focused
    /// last, in the panel or the editor area); `nil` without a workspace or a tab.
    static func coordinatorTarget(of workspace: WorkspaceViewModel?) -> TerminalNotificationTarget? {
        workspace.flatMap { workspace in
            workspace.terminal.actingTabID.map { TerminalNotificationTarget(project: workspace.project.url, tab: $0) }
        }
    }

    /// ⌃⌘T (ADR 2026-12-04 terminal-layout-mode): Show Terminals as Tabs, or Show Terminals in Panel while they are
    /// tabs; every terminal of the key window's project moves. Disabled without a project.
    private var moveTerminalTab: some View {
        let target: TerminalLayoutMode = workspace?.terminal.showsTerminalsAsTabs == true ? .split : .tabs
        return Button {
            workspace?.toggleTerminalLayoutMode()
        } label: {
            Text(verbatim: TerminalLayoutHelpText.title(to: target))
        }
        .keyboardShortcut(keymap.shortcut(for: .moveTerminalTab))
        .disabled(workspace == nil)
    }

    /// G5: disabled with its reason as the item's help (as Review Session Changes): no project, not a repository, a
    /// submodule, or no tab can open.
    private var newAISessionInWorktree: some View {
        let reason = worktrees.newSessionUnavailableReason(workspace)
        return Button {
            guard let workspace else { return }
            let presenter = ProjectWindowPresenter(openWindow: openWindow, dismissWindow: dismissWindow, router: router)
            Task { await worktrees.newSession(in: workspace, presenter: presenter) }
        } label: {
            Text("terminal.menu.newAISessionInWorktree", tableName: "Terminal")
        }
        .keyboardShortcut(keymap.shortcut(for: .newAISessionInWorktree))
        .disabled(reason != nil)
        .help(Text(verbatim: reason?.text() ?? ""))
    }

    /// G9: the key window's acting tab (`TerminalTabsViewModel.actingTabID`, TERMTAB) to the coordinator; disabled with
    /// its reason as the item's help (no hub folder: it names Settings → General).
    private var sendToCoordinator: some View {
        let target = Self.coordinatorTarget(of: workspace)
        let reason = handoff.unavailableReason(for: target)
        return Button {
            guard let target else { return }
            Task { await handoff.begin(target, reveal: false) }
        } label: {
            Text(verbatim: HubHandoffText.menuItem())
        }
        .keyboardShortcut(keymap.shortcut(for: .sendToCoordinator))
        .disabled(reason != nil)
        .help(Text(verbatim: reason?.text() ?? ""))
    }

    private var route: CloseCommandRouter.Route {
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

    @ViewBuilder private var closeLabel: some View {
        if route.closesTab {
            Text("terminal.menu.closeTab", tableName: "Terminal")
        } else {
            Text("terminal.menu.closeWindow", tableName: "Terminal")
        }
    }

    /// Re-evaluates the route at the moment of the action, so a stale menu label never closes the wrong thing.
    private func performClose() {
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
