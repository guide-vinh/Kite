import SwiftUI

/// File menu: Move to Trash (⌘⌫) for the selected file tree row.
///
/// `\.fileTreeActions` is published only while the tree list has focus, and `TrashCommandRouter` also requires a
/// selection and no terminal focus, so ⌘⌫ never acts from the terminal. The item only asks: the confirmation dialog
/// does the trashing.
struct FileCommands: Commands {
    @FocusedValue(\.fileTreeActions) private var actions: FileTreeActionsViewModel?
    @FocusedValue(\.terminalTabs) private var terminal: TerminalTabsViewModel?

    var body: some Commands {
        CommandGroup(after: .saveItem) {
            Divider()
            Button {
                actions?.trashSelection()
            } label: {
                Text("contextMenu.moveToTrash", tableName: "Workspace")
            }
            .keyboardShortcut(ShortcutRegistry.shortcut(for: .moveToTrash).keyboardShortcut)
            .disabled(!isEnabled)
        }
    }

    private var isEnabled: Bool {
        TrashCommandRouter.isEnabled(
            treeFocused: actions != nil,
            terminalFocused: terminal?.isTerminalFocused ?? false,
            hasSelection: actions?.hasSelection ?? false
        )
    }
}
