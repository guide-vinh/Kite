import SwiftUI

/// The items of an editor tab's context menu: sections separated by a divider, disabled items greyed out. Reopen Closed
/// Tab (REOPENTAB) ends the first section, the closing one.
struct EditorTabContextMenuContent: View {
    let menu: EditorTabContextMenu
    let perform: (EditorTabContextAction) -> Void

    var body: some View {
        ForEach(Array(menu.sections.enumerated()), id: \.offset) { index, section in
            if index > 0 {
                Divider()
            }
            ForEach(section) { item in
                Button {
                    perform(item.action)
                } label: {
                    Text(item.action.title, tableName: item.action.tableName)
                }
                .disabled(!item.isEnabled)
            }
            if index == 0 {
                ReopenClosedTabMenuItem()
            }
        }
    }
}
