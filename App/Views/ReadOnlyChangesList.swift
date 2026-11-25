import SwiftUI

/// The read-only rows of "This session" and "Against <base>" (FR-GIT-23, G5-C), in git's order: `GitChangeRowView`
/// without actions (no stage, unstage or discard, no keys for them; `\.gitChanges` is never published here, so the Git
/// menu's Changes items stay disabled). A click selects (its diff in the preview tab), a double click or ↩ pins it.
struct ReadOnlyChangesList: View {
    let rows: [GitChangeRow]
    let repositoryRoot: URL
    let selection: Binding<GitChangeRowID?>
    let openPermanently: (GitChangeRow) -> Void
    let openSelection: () -> Void
    let actions: FileTreeActionsViewModel
    /// The Changes tool window's focus: its key focuses the list, Esc returns to the editor.
    let focus: ToolWindowFocus

    @FocusState private var isListFocused: Bool
    @Environment(\.controlActiveState) private var controlActiveState
    @Environment(\.sidebarTypography) private var typography
    @Environment(\.changesRowHoverOverride) private var hoverOverride

    var body: some View {
        List(selection: selection) {
            ForEach(rows) { row in
                let isForcedHover = hoverOverride == row.rowID
                SidebarListRow(style: selectionStyle(of: row), isForcedHover: isForcedHover) {
                    GitChangeRowView(row: row, isForcedHover: isForcedHover) // No `perform`: no actions on hover.
                }
                .takesFirstClick() // UX1-12.
                .tag(row.rowID)
                .simultaneousGesture(TapGesture(count: 2).onEnded {
                    openPermanently(row)
                })
                .contextMenu {
                    let menu = actions.menu(for: actions.changeTarget(for: row, repositoryRoot: repositoryRoot))
                    FileContextMenuContent(menu: menu) { action in
                        actions.perform(action, from: menu)
                    }
                }
            }
        }
        .onKeyPress(.return) {
            openSelection()
            return .handled
        }
        .focused($isListFocused)
        .toolWindowFocus(focus, isFocused: $isListFocused)
        .listStyle(.sidebar)
        .scrollContentBackground(.hidden)
        .environment(\.defaultMinListRowHeight, typography.changeRowHeight)
        .environment(\.sidebarRowSize, .small) // The medium sidebar default is taller than 24 pt.
    }

    private func selectionStyle(of row: GitChangeRow) -> RowSelectionStyle {
        RowSelectionStyle(
            isSelected: selection.wrappedValue == row.rowID,
            isListFocused: isListFocused,
            isWindowKey: controlActiveState == .key
        )
    }
}
