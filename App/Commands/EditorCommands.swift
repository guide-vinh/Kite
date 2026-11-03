import AppKit
import SwiftUI

/// File > Save (⌘S) and the Edit menu's find items (Find… ⌘F, Find Next ⌘G, Find Previous ⇧⌘G, Use Selection for
/// Find ⌘E) for the key project window's active editor tab.
///
/// Placement: `TerminalCommands` already replaces the system `.saveItem` group with the single routed ⌘W Close item,
/// so a second `CommandGroup(replacing: .saveItem)` would compete for that slot. A group placed `after: .saveItem`
/// is not shown at all once `.saveItem` is replaced (measured in the hosted app's real main menu on macOS 27,
/// `TerminalMenuTests`), so Save is placed after the New items: the File menu reads Open Folder…, Open Recent,
/// New Terminal Tab, Save, Move to Trash (`FileCommands`), then Close. The item is disabled when the key window has
/// no document with unsaved changes, or it is read-only or deleted on disk (`EditorViewModel.canSave`). A failed
/// save shows in that window's banner. The find items send their text-finder action to the first responder
/// (`TextFinderCommand`); they are disabled while the key window has no open document.
struct EditorCommands: Commands {
    /// The current keymap (`KeymapSettingsViewModel.keymap`, passed by value so a new preset is a new input and SwiftUI
    /// rebuilds the items' key equivalents).
    let keymap: Keymap
    @FocusedValue(\.workspace) private var workspace: WorkspaceViewModel?

    var body: some Commands {
        CommandGroup(after: .newItem) {
            Button {
                guard let editor = workspace?.editorTabs.activeEditor else { return }
                Task {
                    await editor.save()
                }
            } label: {
                Text("editor.menu.save", tableName: "Editor")
            }
            .keyboardShortcut(keymap.shortcut(for: .save))
            .disabled(!(workspace?.editorTabs.activeEditor?.canSave ?? false))
        }
        CommandGroup(after: .textEditing) {
            findItem("editor.menu.find", .showFindInterface, shortcut: .find)
            findItem("editor.menu.findNext", .nextMatch, shortcut: .findNext)
            findItem("editor.menu.findPrevious", .previousMatch, shortcut: .findPrevious)
            findItem("editor.menu.useSelectionForFind", .setSearchString, shortcut: .useSelectionForFind)
        }
    }

    private func findItem(
        _ title: LocalizedStringKey,
        _ action: NSTextFinder.Action,
        shortcut: ShortcutAction
    ) -> some View {
        Button {
            TextFinderCommand.perform(action, in: NSApp.keyWindow)
        } label: {
            Text(title, tableName: "Editor")
        }
        .keyboardShortcut(keymap.shortcut(for: shortcut))
        .disabled(workspace?.editorTabs.activeEditor?.document == nil)
    }
}
