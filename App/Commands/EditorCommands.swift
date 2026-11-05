import AppKit
import SwiftUI

/// File > Save (⌘S) and the Edit menu's find items (Find…, Replace…, Find Next, Find Previous, Use Selection for
/// Find; keys from the current keymap) for the key project window's active editor tab, and the find items also for its
/// focused Kite terminal.
///
/// Placement: `TerminalCommands` already replaces the system `.saveItem` group with the single routed ⌘W Close item,
/// so a second `CommandGroup(replacing: .saveItem)` would compete for that slot. A group placed `after: .saveItem`
/// is not shown at all once `.saveItem` is replaced (measured in the hosted app's real main menu on macOS 27,
/// `TerminalMenuTests`), so Save is placed after the New items: the File menu reads Open Folder…, Open Recent,
/// New Terminal Tab, Save, Move to Trash (`FileCommands`), then Close. The item is disabled when the key window has
/// no document with unsaved changes, or it is read-only or deleted on disk (`EditorViewModel.canSave`). A failed
/// save shows in that window's banner. The find items send their text-finder action to the first responder
/// (`TextFinderCommand`). `FindMenuRouter` decides when they are enabled: while the key window has an open document
/// (as before), or while its terminal has keyboard focus and the responder chain has a text-finder target (for Find…
/// one that validates it; Find Next, Find Previous and Use Selection for Find need only the target, and with the
/// terminal focused every item validates again when it fires and does nothing if that fails). Replace… shows the find
/// bar in replace mode and is enabled only while the editor has keyboard focus and its document is writable
/// (`EditorLineCommandRouter.canEdit`); it never applies to the terminal.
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
            replaceItem
            findItem("editor.menu.findNext", .nextMatch, shortcut: .findNext)
            findItem("editor.menu.findPrevious", .previousMatch, shortcut: .findPrevious)
            findItem("editor.menu.useSelectionForFind", .setSearchString, shortcut: .useSelectionForFind)
        }
    }

    private var replaceItem: some View {
        let tabs = workspace?.editorTabs
        let isEnabled = EditorLineCommandRouter.canEdit(
            editorFocused: tabs?.isEditorFocused ?? false, document: tabs?.activeEditor?.document
        )
        return Button {
            guard isEnabled else { return }
            TextFinderCommand.perform(.showReplaceInterface, in: NSApp.keyWindow)
        } label: {
            Text("editor.menu.replace", tableName: "Editor")
        }
        .keyboardShortcut(keymap.shortcut(for: .replace))
        .disabled(!isEnabled)
    }

    private func findItem(
        _ title: LocalizedStringKey,
        _ action: NSTextFinder.Action,
        shortcut: ShortcutAction
    ) -> some View {
        let terminalFocused = workspace?.terminal.isTerminalFocused ?? false
        let isEnabled = FindMenuRouter.isEnabled(
            action,
            hasEditorDocument: workspace?.editorTabs.activeEditor?.document != nil,
            terminalFocused: terminalFocused,
            window: NSApp.keyWindow
        )
        return Button {
            FindMenuRouter.perform(
                action, terminalFocused: workspace?.terminal.isTerminalFocused ?? false, window: NSApp.keyWindow
            )
        } label: {
            Text(title, tableName: "Editor")
        }
        .keyboardShortcut(keymap.shortcut(for: shortcut))
        .disabled(!isEnabled)
    }
}
