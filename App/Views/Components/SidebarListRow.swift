import SwiftUI

/// A sidebar list row (file tree, Changes) on the glass: its content with the row insets, the prominence its text
/// reads (white on the focused selection) and the plate behind it (`SelectionBackgroundView`), which also shows the
/// `HoverFill` plate while the pointer is over the row (spec §9). The hover is the row's own state.
struct SidebarListRow<Content: View>: View {
    let style: RowSelectionStyle
    /// Shows the hover plate without a pointer (snapshot evidence).
    var isForcedHover = false
    /// Files dragged over the tree would go into this row's folder (`TreeDropHighlight`).
    var isDropTarget = false
    @ViewBuilder let content: Content
    @State private var isHovered = false

    var body: some View {
        content
            .environment(\.backgroundProminence, style.prominence)
            .onHover { isHovered = $0 }
            .listRowInsets(Layout.sidebarRowInsets)
            .listRowBackground(
                SelectionBackgroundView(style: style, isHovered: isHovered || isForcedHover)
                    .overlay {
                        if isDropTarget {
                            TreeDropHighlight()
                        }
                    }
            )
    }
}
