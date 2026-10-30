import SwiftUI

/// File > Open Quickly… (⌘P) and Edit > Find in Files… (⇧⌘F) for the key project window.
///
/// Placement: SwiftUI's File menu has Page Setup… and Print… (⌘P) in the `.printItem` group. Kite prints nothing, so
/// that group is replaced by Open Quickly…, and exactly one ⌘P item exists (`SearchMenuTests`). Find in Files… goes
/// after the text-editing group, next to Find… (⌘F, `EditorCommands`). Both items act on `\.workspace`, published
/// only by project windows, so they are disabled while the Welcome window (or no window) is key. As menu key
/// equivalents they are handled by the main menu before the focused view's `keyDown`, so ⌘P / ⇧⌘F typed in the
/// terminal never reach the shell (see `ShortcutRegistry`).
struct SearchCommands: Commands {
    @FocusedValue(\.workspace) private var workspace: WorkspaceViewModel?

    var body: some Commands {
        CommandGroup(replacing: .printItem) {
            Button {
                workspace?.quickOpen.present()
            } label: {
                Text("search.menu.openQuickly", tableName: "Search")
            }
            .keyboardShortcut(ShortcutRegistry.shortcut(for: .quickOpen).keyboardShortcut)
            .disabled(workspace == nil)
        }
        CommandGroup(after: .textEditing) {
            Button {
                workspace?.showFindInFiles()
            } label: {
                Text("search.menu.findInFiles", tableName: "Search")
            }
            .keyboardShortcut(ShortcutRegistry.shortcut(for: .findInFiles).keyboardShortcut)
            .disabled(workspace == nil)
        }
    }
}
