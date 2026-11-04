import SwiftUI

/// View > Tool Windows: Files, Changes, Search and Terminal with the current keymap's keys (JetBrains ⌘1 / ⌘0 / ⌘3 /
/// ⌥F12, Kite classic ⌘1 / ⌘2 / ⌘3 / ⌃`) and a check mark while shown. Choosing one, or pressing its key, toggles it
/// IntelliJ-style in the key project window (`ToolWindowsViewModel.toggle`: show and focus, focus, or hide and focus
/// the editor); every item is disabled without a key project window (`\.workspace`). As menu key equivalents the keys
/// are handled by the main menu before the focused view, so the terminal never receives them. JetBrains' second
/// Changes key (⌘9) is a hidden item next to Changes (`ChangesToolWindowAlias`, installed by the app delegate).
///
/// Placement: the View menu after Bigger / Smaller / Actual Size (`ViewCommands`), before SwiftUI's toolbar group.
struct ToolWindowCommands: Commands {
    /// The current keymap (`KeymapSettingsViewModel.keymap`, passed by value so a new preset is a new input and SwiftUI
    /// rebuilds the items' key equivalents).
    let keymap: Keymap
    @FocusedValue(\.workspace) private var workspace: WorkspaceViewModel?

    var body: some Commands {
        CommandGroup(before: .toolbar) {
            Menu {
                ForEach(ToolWindow.allCases, id: \.self) { toolWindow in
                    Toggle(isOn: isShown(toolWindow)) {
                        Text(verbatim: toolWindow.title())
                    }
                    .keyboardShortcut(keymap.shortcut(for: toolWindow.shortcutAction))
                    .disabled(workspace == nil)
                }
            } label: {
                Text("menu.view.toolWindows", tableName: "Workspace")
            }
            Divider()
        }
    }

    /// Checked while shown; any change (a click or the key) toggles the tool window rather than setting the value.
    private func isShown(_ toolWindow: ToolWindow) -> Binding<Bool> {
        Binding(
            get: { workspace?.toolWindows.isVisible(toolWindow) ?? false },
            set: { _ in workspace?.toggleToolWindow(toolWindow) }
        )
    }
}
