import SwiftUI

/// The Welcome recents card's rows (48 pt, radius 8, inset 8 pt from the card's sides), scrolling when they do not fit,
/// or "No recent projects". The hovered (else the first) available row sits on `CardBackground`
/// (`RecentRowHighlight`). Each row has a "Remove from Recent Projects" context menu.
struct RecentProjectsListView: View {
    let items: [RecentProjectItem]
    /// The trailing branch line of a row (round 3), or `nil` for none.
    var branch: (RecentProjectItem) -> RecentBranch? = { _ in nil }
    let onOpen: (RecentProjectItem) -> Void
    let onRemove: (RecentProjectItem) -> Void
    @Environment(\.uiScale) private var scale
    @Environment(\.palette) private var palette

    @State private var hoveredID: RecentProjectItem.ID?

    var body: some View {
        if items.isEmpty {
            Text("welcome.recents.empty")
                .uiFont(Typography.recentPath)
                .foregroundStyle(palette.secondaryLabel)
                .padding(.horizontal, scale.length(Layout.welcomeRecentsHeaderInset))
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        } else {
            ScrollView(.vertical) {
                rows
                    .padding(.horizontal, scale.length(Layout.welcomeRecentsRowInset))
                    .padding(.bottom, scale.length(Layout.welcomeRecentsRowInset))
            }
            .scrollIndicators(.automatic)
        }
    }

    private var rows: some View {
        let highlighted = RecentRowHighlight.highlightedID(in: items, hovered: hoveredID)
        return LazyVStack(spacing: 0) {
            ForEach(items) { item in
                RecentProjectRowView(item: item, branch: branch(item)) {
                    onOpen(item)
                }
                .background(rowBackground(isHighlighted: item.id == highlighted))
                .onHover { isHovering in
                    if isHovering {
                        hoveredID = item.id
                    } else if hoveredID == item.id {
                        hoveredID = nil
                    }
                }
                .contextMenu {
                    Button("recents.remove") {
                        onRemove(item)
                    }
                }
            }
        }
    }

    private func rowBackground(isHighlighted: Bool) -> some View {
        RoundedRectangle(cornerRadius: Layout.Radius.group, style: .continuous)
            .fill(isHighlighted ? palette.cardBackground : palette.clear)
    }
}
