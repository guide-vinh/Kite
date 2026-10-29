import SwiftUI

/// The Welcome screen's recent projects column: the "Recent Projects" header over a sidebar `List` of 44 pt rows,
/// or "No recent projects". Each row has a "Remove from Recent Projects" context menu.
struct RecentProjectsListView: View {
    let items: [RecentProjectItem]
    let onOpen: (RecentProjectItem) -> Void
    let onRemove: (RecentProjectItem) -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: Layout.spacingXSmall) {
            Text("welcome.recents.title")
                .font(Typography.sectionHeader)
                .foregroundStyle(Palette.secondaryLabel)
                .padding(.horizontal, Layout.spacingXLarge + Layout.spacingXSmall)
                .padding(.top, Layout.spacingLarge)
            if items.isEmpty {
                Text("welcome.recents.empty")
                    .font(Typography.callout)
                    .foregroundStyle(Palette.secondaryLabel)
                    .padding(.horizontal, Layout.spacingXLarge + Layout.spacingXSmall)
                    .padding(.top, Layout.spacingMedium)
                Spacer(minLength: 0)
            } else {
                list
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
    }

    private var list: some View {
        List(items) { item in
            RecentProjectRowView(item: item) {
                onOpen(item)
            }
            .contextMenu {
                Button("recents.remove") {
                    onRemove(item)
                }
            }
        }
        .listStyle(.sidebar)
        .scrollContentBackground(.hidden)
        .environment(\.defaultMinListRowHeight, Layout.recentRowHeight)
    }
}
