import SwiftUI

/// The recent projects list on the welcome screen. Missing folders are disabled and marked "Folder not found".
struct RecentProjectsListView: View {
    let items: [RecentProjectItem]
    let onOpen: (RecentProjectItem) -> Void
    let onRemove: (RecentProjectItem) -> Void

    var body: some View {
        if items.isEmpty {
            Text("welcome.recents.empty")
                .foregroundStyle(.secondary)
        } else {
            List(items) { item in
                row(for: item)
                    .contextMenu {
                        Button("recents.remove") {
                            onRemove(item)
                        }
                    }
            }
            .listStyle(.bordered)
            .frame(maxHeight: Layout.recentsMaxHeight)
        }
    }

    private func row(for item: RecentProjectItem) -> some View {
        Button {
            onOpen(item)
        } label: {
            Label {
                VStack(alignment: .leading, spacing: Layout.recentRowLineSpacing) {
                    Text(verbatim: item.name)
                    Text(verbatim: item.displayPath)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                    if !item.isAvailable {
                        Text("recents.missing")
                            .font(.caption)
                            .foregroundStyle(Color(nsColor: .systemRed))
                    }
                }
            } icon: {
                Image(systemName: item.isAvailable ? SymbolName.folder : SymbolName.missingFolder)
            }
            .padding(.vertical, Layout.recentRowVerticalPadding)
            .frame(maxWidth: .infinity, alignment: .leading)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .disabled(!item.isAvailable)
        .opacity(item.isAvailable ? Layout.fullOpacity : Layout.unavailableOpacity)
    }
}
