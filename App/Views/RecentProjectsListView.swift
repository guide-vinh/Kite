import SwiftUI

/// The Welcome screen's recent projects column: the uppercase "Recent Projects" header over 52 pt rows, or
/// "No recent projects". The group is vertically centred in the column and scrolls only when it does not fit. The
/// hovered (else the first) available row sits on the card fill with a trailing chevron (`RecentRowHighlight`). Each
/// row has a
/// "Remove from Recent Projects" context menu.
struct RecentProjectsListView: View {
    let items: [RecentProjectItem]
    let icons: FileIconStore
    let onOpen: (RecentProjectItem) -> Void
    let onRemove: (RecentProjectItem) -> Void
    @Environment(\.palette) private var palette

    @State private var hoveredID: RecentProjectItem.ID?

    var body: some View {
        ViewThatFits(in: .vertical) {
            group
            ScrollView(.vertical) {
                group
                    .padding(.vertical, Layout.spacingLarge)
            }
        }
        .padding(.horizontal, Layout.recentsHorizontalPadding)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private var group: some View {
        VStack(alignment: .leading, spacing: Layout.spacingXSmall) {
            SectionHeaderView(title: Text("welcome.recents.title"))
                .padding(.horizontal, Layout.spacingMedium)
            if items.isEmpty {
                Text("welcome.recents.empty")
                    .font(Typography.callout)
                    .foregroundStyle(palette.secondaryLabel)
                    .padding(.horizontal, Layout.spacingMedium)
                    .padding(.top, Layout.spacingMedium)
            } else {
                rows
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var rows: some View {
        let highlighted = RecentRowHighlight.highlightedID(in: items, hovered: hoveredID)
        return VStack(spacing: 0) {
            ForEach(items) { item in
                RecentProjectRowView(item: item, icons: icons, isHighlighted: item.id == highlighted) {
                    onOpen(item)
                }
                .padding(.horizontal, Layout.spacingMedium)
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
        RoundedRectangle(cornerRadius: Layout.panelCornerRadius)
            .fill(isHighlighted ? palette.cardBackground : palette.clear)
    }
}
