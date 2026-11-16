import EditorKit
import SwiftUI

/// Edit menu: Go to Line…, the Line group (Toggle Line Comment, Duplicate Line or Selection, Delete Line, Move Line
/// Up, Move Line Down) and Select Next Occurrence (multiple carets) for the key project window's active editor; keys
/// from the current keymap. Select Next Occurrence only selects, so it is enabled like Go to Line… (read-only files
/// too).
///
/// Every item is disabled unless that editor has keyboard focus (`EditorLineCommandRouter`), so the keys reach the
/// terminal and the tree elsewhere; with a terminal focused the keys without ⌘ (JetBrains ⌃G, ⌥⇧↑, ⌥⇧↓) are also taken
/// off the items, so a stale editor focus report never takes them from the program (step 50 A7). The line actions
/// edit the editor's selection through EditorKit (`EditorBuffer.perform(_:)`, one undo step). Delete Line has no key
/// equivalent here: its key (⌘⌫ in JetBrains) is
/// an editor key command (`EditorLineKeyCommands`), because the same key is File > Move to Trash for the tree and one
/// key is never given to two menu items.
struct EditorLineCommands: Commands {
    /// The current keymap (`KeymapSettingsViewModel.keymap`, passed by value so a new preset is a new input and SwiftUI
    /// rebuilds the items' key equivalents).
    let keymap: Keymap
    @FocusedValue(\.workspace) private var workspace: WorkspaceViewModel?

    var body: some Commands {
        CommandGroup(after: .textEditing) {
            Divider()
            Button {
                guard canGoToLine else { return }
                workspace?.showGoToLine()
            } label: {
                Text("editor.menu.goToLine", tableName: "Editor")
            }
            .keyboardShortcut(keymap.shortcut(for: .goToLine))
            .disabled(!canGoToLine)
            Divider()
            lineItem("editor.menu.toggleLineComment", .toggleComment, shortcut: .toggleLineComment)
            lineItem("editor.menu.duplicateLine", .duplicate, shortcut: .duplicateLine)
            lineItem("editor.menu.deleteLine", .deleteLine, shortcut: nil)
            lineItem("editor.menu.moveLineUp", .moveUp, shortcut: .moveLineUp)
            lineItem("editor.menu.moveLineDown", .moveDown, shortcut: .moveLineDown)
            Divider()
            Button {
                guard canGoToLine else { return } // Re-checked at click time, as the line items.
                tabs?.activeEditor?.document?.buffer.selectNextOccurrence()
            } label: {
                Text("editor.menu.selectNextOccurrence", tableName: "Editor")
            }
            .keyboardShortcut(keymap.menuShortcut(for: .selectNextOccurrence, terminalFocused: isTerminalFocused))
            .disabled(!canGoToLine)
        }
    }

    private var tabs: EditorTabsViewModel? {
        workspace?.editorTabs
    }

    private var isTerminalFocused: Bool {
        workspace?.terminal.isTerminalFocused ?? false
    }

    private var canGoToLine: Bool {
        EditorLineCommandRouter.canGoToLine(
            editorFocused: tabs?.isEditorFocused ?? false, document: tabs?.activeEditor?.document
        )
    }

    private func canPerform(_ action: EditorLineAction) -> Bool {
        EditorLineCommandRouter.canPerform(
            action, editorFocused: tabs?.isEditorFocused ?? false, document: tabs?.activeEditor?.document
        )
    }

    private func lineItem(
        _ title: LocalizedStringKey,
        _ action: EditorLineAction,
        shortcut: ShortcutAction?
    ) -> some View {
        Button {
            // Re-checked at click time: focus may have moved since SwiftUI last evaluated the menu.
            guard canPerform(action) else { return }
            tabs?.activeEditor?.document?.buffer.perform(action)
        } label: {
            Text(title, tableName: "Editor")
        }
        .keyboardShortcut(shortcut.flatMap { keymap.menuShortcut(for: $0, terminalFocused: isTerminalFocused) })
        .disabled(!canPerform(action))
    }
}
