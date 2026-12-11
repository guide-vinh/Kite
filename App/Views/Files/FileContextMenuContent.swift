import SwiftUI

/// The items of a file context menu (tree row, tree empty area or Changes row): sections separated by dividers,
/// disabled items greyed out, Move to Trash destructive with its ⌘⌫ hint, Copy, Paste and Duplicate with ⌘C, ⌘V, ⌘D.
struct FileContextMenuContent: View {
    let menu: FileContextMenu
    let perform: (FileContextAction) -> Void
    @Environment(\.keymap) private var keymap

    var body: some View {
        ForEach(Array(menu.sections.enumerated()), id: \.offset) { index, section in
            if index > 0 {
                Divider()
            }
            ForEach(section) { item in
                button(for: item)
            }
        }
    }

    @ViewBuilder private func button(for item: FileContextMenuItem) -> some View {
        let button = Button(role: item.action.isDestructive ? .destructive : nil) {
            perform(item.action)
        } label: {
            Text(item.action.title, tableName: "Workspace")
        }
        .disabled(!item.isEnabled)
        if let shortcut = item.action.shortcut(in: keymap) {
            button.keyboardShortcut(shortcut.keyboardShortcut)
        } else {
            button
        }
    }
}
