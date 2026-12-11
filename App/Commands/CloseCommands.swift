import AppKit
import SwiftUI

/// File > Close Tab / Close Window, the single ⌘W item (FR-KEY-04, FR-TERM-06).
///
/// - ⌘W is the system File > Close (window) shortcut. Two items with the same key equivalent would compete. On macOS 27
///   a `CommandGroup(replacing: .saveItem)` item is never added to the menu and the system Close keeps ⌘W (FIXBASICS:
///   ⌘W in an editor or a terminal closed the window). So the ⌘W item sits after New Item, where SwiftUI takes the key
///   away from the system Close (which stays, without a key, as Close and its ⌥ alternate Close All).
/// - Groups placed `after: .newItem` appear in the order `KiteApp` declares them, so this struct is declared after
///   `FileCommands`: the File menu keeps … Save, Move to Trash, then Close (`FileAndFindMenuTests`).
/// - ONE item whose action `CloseCommandRouter` decides: close the terminal tab while a terminal view has keyboard
///   focus, the active editor tab while an editor has keyboard focus (`EditorTabsViewModel.isEditorFocused`) or the
///   keyboard is outside both and the project window is in front, otherwise send `performClose(_:)` through the
///   responder chain, exactly what the system item does. With no key or main window the route is `.none` and the
///   action does nothing.
/// - The item is never disabled (WELCOMECMDW): SwiftUI evaluates this body at launch, before Welcome exists, and again
///   only when a focused value or the keymap changes. Welcome sets no focused value, so a "no window" read at launch
///   kept the item disabled and ⌘W did nothing on the fresh Welcome window (hosted row dockreopen/c08-none-known).
///   The route is read at the moment of the action instead.
struct CloseCommands: Commands {
    /// The current keymap (`KeymapSettingsViewModel.keymap`, passed by value so a new preset is a new input and SwiftUI
    /// rebuilds the item's key equivalent).
    let keymap: Keymap
    @FocusedValue(\.terminalTabs) private var terminal: TerminalTabsViewModel?
    @FocusedValue(\.workspace) private var workspace: WorkspaceViewModel?

    var body: some Commands {
        CommandGroup(after: .newItem) {
            Button {
                performClose()
            } label: {
                closeLabel
            }
            .keyboardShortcut(keymap.shortcut(for: .closeTerminalTab))
            // REOPENTAB (ADR 2026-12-11-reopen-closed-tab): the focused project's closed-tab list, disabled when empty.
            Button {
                workspace?.reopenClosedTab()
            } label: {
                Text("reopenClosedTab.menu.title", tableName: "Workspace")
            }
            .keyboardShortcut(keymap.shortcut(for: .reopenClosedTab))
            .disabled(!(workspace?.closedTabs.canReopen ?? false))
        }
    }

    private var route: CloseCommandRouter.Route {
        target.route
    }

    private var target: CloseTarget {
        CloseTarget(terminal: terminal, workspace: workspace)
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
        target.perform(target.route)
    }
}
