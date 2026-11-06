import AppKit
import SwiftUI

/// File menu: Move to Trash (⌘⌫) for the selected file tree row.
///
/// Placement: `TerminalCommands` replaces the system `.saveItem` group, and a group placed `after: .saveItem` is then
/// not rendered at all (measured in the hosted app's real main menu, `FileAndFindMenuTests`). The item is therefore
/// placed after the New items, after Save (`EditorCommands`): the File menu reads Open Folder…, Open Recent, New
/// Terminal Tab, Save, Move to Trash, then Close.
///
/// `\.fileTreeActions` is published only while the tree list has focus, and `TrashCommandRouter` also requires a
/// selection and neither terminal nor editor focus, so ⌘⌫ never trashes from the terminal or the editor. A disabled
/// item's key equivalent is not performed and AppKit passes ⌘⌫ on to the first responder (the editor deletes to the
/// start of the line; `TrashShortcutRoutingTests`). The item only asks: the confirmation dialog does the trashing.
struct FileCommands: Commands {
    /// The current keymap (`KeymapSettingsViewModel.keymap`, passed by value so a new preset is a new input and SwiftUI
    /// rebuilds the items' key equivalents).
    let keymap: Keymap
    /// While its card is open the item is disabled: ⌘⌫ removes a recent project there (`TrashCommandRouter`).
    let switcher: ProjectSwitcherViewModel
    @FocusedValue(\.fileTreeActions) private var actions: FileTreeActionsViewModel?
    @FocusedValue(\.terminalTabs) private var terminal: TerminalTabsViewModel?

    var body: some Commands {
        CommandGroup(after: .newItem) {
            Divider()
            Button {
                // Re-checked at click time: focus may have moved since SwiftUI last evaluated the menu.
                guard isEnabled else { return }
                actions?.trashSelection()
            } label: {
                Text("contextMenu.moveToTrash", tableName: "Workspace")
            }
            .keyboardShortcut(keymap.shortcut(for: .moveToTrash))
            .disabled(!isEnabled)
        }
    }

    private var isEnabled: Bool {
        TrashCommandRouter.isEnabled(
            treeFocused: actions != nil,
            terminalFocused: terminal?.isTerminalFocused ?? false,
            editorFocused: isTextViewFocused,
            hasSelection: actions?.hasSelection ?? false,
            switcherOpen: switcher.isPresented
        )
    }

    /// The key window's first responder is a text view: the editor (or a text field's field editor).
    private var isTextViewFocused: Bool {
        NSApp.keyWindow?.firstResponder is NSTextView
    }
}
