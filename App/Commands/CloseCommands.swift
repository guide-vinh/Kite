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
///   responder chain, exactly what the system item does. With no key or main window the item is disabled (`.none`),
///   like the system item. `hasWindow` is read when SwiftUI re-evaluates this body (e.g. when the focused scene value
///   changes) and again at click time.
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
            .disabled(route == CloseCommandRouter.Route.none)
        }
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
