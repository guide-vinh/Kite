#if DEBUG
    import AppKit
    import CoreKit

    /// LIVEFREE: what the live-check hook does with a ⌘ key stroke while the copy is not the active app. SwiftUI's menu
    /// items act on the key window's focused values, and an inactive app has no key window, so the menu takes the key
    /// but its items do nothing. The stroke is then looked up in the current keymap (so a key the keymap does not bind
    /// to the action is not done), and the few actions the background checks use run the same view-model call as their
    /// menu item, on the target window's workspace. Any other action is "not done" and the check needs the app active.
    @MainActor
    struct LiveCheckKeyActions {
        let keymap: @MainActor () -> Keymap
        let workspaces: @MainActor () -> [WorkspaceViewModel]
        /// Window → Coordinator Dashboard for the project: shows or hides the panel when the project is the hub (the
        /// menu item's call); `false` when it is not (the item is disabled there).
        var toggleDashboard: @MainActor (URL) -> Bool = { _ in false }
        /// Window → Next / Previous Project from the project: the rail's step
        /// (`ProjectRailViewModel.goToAdjacentProject`); `false` with fewer than two projects (the item is disabled
        /// there).
        var cycleProject: @MainActor (ProjectCycleDirection, URL) -> Bool = { _, _ in false }
        /// The sessions board's rows (`SessionsBoardViewModel.rows`): Window → AI Sessions opens the card on them.
        var boardRows: @MainActor () -> [MenuBarSessionRow] = { [] }

        /// The keymap action bound to `key` with `flags` (`key` as AppKit reports it without modifiers). The grave key
        /// (`keyCode`) with ⌘ / ⇧⌘ is matched by key code, as `ProjectCycleKeyMonitor` does, whatever its character.
        func action(key: String, keyCode: UInt16 = 0, flags: NSEvent.ModifierFlags) -> ShortcutAction? {
            if let direction = ProjectCycleDirection(keyCode: keyCode, modifiers: flags, keymap: keymap()) {
                return direction == .next ? .nextProject : .previousProject
            }
            guard let character = key.lowercased().first else {
                return nil
            }
            let modifiers = Set(ShortcutModifier.allCases.filter { flags.contains($0.modifierFlag) })
            let shortcut = Shortcut(key: character, modifiers: modifiers)
            return keymap().bindings.first { $0.shortcut == shortcut }?.action
        }

        /// Runs `action` on the workspace shown in `window`; the reply says which route ran.
        func perform(_ action: ShortcutAction, in window: NSWindow) -> LiveCheckHookReply {
            let identity = ObjectIdentifier(window)
            guard let workspace = workspaces().first(where: { $0.hostsWindow?(identity) == true }) else {
                return LiveCheckHookReply(isDone: false, detail: "no project shown in the target window")
            }
            switch action {
            case .moveTerminalTab:
                workspace.toggleTerminalLayoutMode()
            case .newTerminalTab:
                workspace.terminal.newTab()
            case .openLastTerminalImage: // IMGLINK: the menu item's call.
                workspace.openLastTerminalImage()
            case .splitEditorTab, .focusLeftEditorPane, .focusRightEditorPane:
                return performPane(action, on: workspace)
            case .nextProject, .previousProject:
                guard cycleProject(action == .nextProject ? .next : .previous, workspace.project.url) else {
                    return LiveCheckHookReply(isDone: false, detail: "\(action): fewer than two projects")
                }
            case .showSessionsBoard: // ATTENTION: the menu item's call; the card opens or closes, nothing is activated.
                workspace.sessionsBoardCard.toggle(rows: boardRows())
            case .toggleCoordinatorDashboard:
                guard toggleDashboard(workspace.project.url) else {
                    return LiveCheckHookReply(isDone: false, detail: "toggleCoordinatorDashboard: not the hub's window")
                }
            case .scrollbackTop, .scrollbackBottom, .scrollbackPageUp, .scrollbackPageDown:
                // Like the menu item: a view already there (or no focused terminal) does not move, and that is no
                // error.
                let moved = Self.scrollbackMove(action).map { workspace.terminal.moveFocusedViewport($0) } ?? false
                return LiveCheckHookReply(isDone: true, detail: "background route: \(action), moved: \(moved)")
            default:
                return LiveCheckHookReply(
                    isDone: false,
                    detail: "\(action): no background route (needs the app active)"
                )
            }
            return LiveCheckHookReply(isDone: true, detail: "background route: \(action)")
        }

        /// SPLIT: the editor pane items' calls (Split Editor Tab, Focus Left / Right Pane).
        private func performPane(_ action: ShortcutAction, on workspace: WorkspaceViewModel) -> LiveCheckHookReply {
            if action == .splitEditorTab {
                guard workspace.splitActiveEditorTab() != nil else {
                    return LiveCheckHookReply(isDone: false, detail: "splitEditorTab: the active tab cannot move")
                }
            } else {
                guard workspace.focusEditorPane(action == .focusLeftEditorPane ? .primary : .secondary) != nil else {
                    return LiveCheckHookReply(
                        isDone: false,
                        detail: "\(action): not split, or that pane has the keyboard"
                    )
                }
            }
            return LiveCheckHookReply(isDone: true, detail: "background route: \(action)")
        }

        private static func scrollbackMove(_ action: ShortcutAction) -> TerminalScrollbackMove? {
            TerminalScrollbackMove.allCases.first { $0.shortcutAction == action }
        }
    }
#endif
