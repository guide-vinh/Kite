import AppKit
import SwiftUI

/// Terminal menu items: New Terminal Tab (⌘T), New Terminal in Editor Area and Move Terminal Tab to Editor Area / to
/// Panel (⌃⌘T, TERMTAB), New AI Session (⇧⌘T), New AI Session in New Worktree… (⌃⇧⌘T, G5),
/// Resume AI Session… (⌃⌥⌘T, G4), Resume All AI Sessions (⌃⌥⇧⌘T, AUTORESUME), Send to Coordinator… (⌃⌥⌘H, G9),
/// Rename Terminal Tab… (no shortcut, FR-TERM-17), Command History… (⇧⌘H) and Clear Command History… (asks first;
/// FR-TERM-21). The ⌘W item is `CloseCommands`.
///
/// Shortcut conflicts with system items (documented here and in `docs/slp/reports/07c-terminal-ui.md`):
/// - ⌘W: the single routed item is `CloseCommands`, declared after `FileCommands` (File menu order).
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
}
