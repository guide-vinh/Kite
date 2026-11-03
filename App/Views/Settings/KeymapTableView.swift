import SwiftUI

/// The read-only shortcut table of Settings > Keymap: a header (Action, Shortcut), then one row per action in a
/// scrolling list of fixed height, on the theme's card background.
struct KeymapTableView: View {
    let rows: [KeymapRow]
    @Environment(\.palette) private var palette

    var body: some View {
        VStack(spacing: 0) {
            header
            palette.separator.frame(height: Layout.hairlineWidth)
            ScrollView {
                LazyVStack(spacing: 0) {
                    ForEach(rows) { row in
                        KeymapRowView(row: row)
                        palette.separator.frame(height: Layout.hairlineWidth)
                    }
                }
            }
            .frame(height: Layout.keymapTableHeight)
            .overlay {
                if rows.isEmpty {
                    Text("settings.keymap.noMatches", tableName: "Settings")
                        .font(Typography.callout)
                        .foregroundStyle(palette.secondaryLabel)
                }
            }
        }
        .background(palette.cardBackground)
        .clipShape(RoundedRectangle(cornerRadius: Layout.insetCornerRadius))
        .overlay {
            RoundedRectangle(cornerRadius: Layout.insetCornerRadius)
                .strokeBorder(palette.separator, lineWidth: Layout.hairlineWidth)
        }
    }

    private var header: some View {
        HStack {
            Text("settings.keymap.column.action", tableName: "Settings")
            Spacer()
            Text("settings.keymap.column.shortcut", tableName: "Settings")
        }
        .font(Typography.callout.weight(.semibold))
        .foregroundStyle(palette.secondaryLabel)
        .padding(.horizontal, Layout.spacingLarge)
        .padding(.vertical, Layout.spacingXSmall)
    }
}
