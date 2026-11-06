import SwiftUI

/// The read-only shortcut table of Settings > Keymap: a header (Action, Shortcut), then one row per action in a
/// scrolling list of fixed height. It sits inside a `SettingsGroup`, whose card box draws its background and edge.
struct KeymapTableView: View {
    let rows: [KeymapRow]
    @Environment(\.uiScale) private var scale
    @Environment(\.palette) private var palette

    var body: some View {
        VStack(spacing: 0) {
            header
            SettingsRowDivider()
            ScrollView {
                LazyVStack(spacing: 0) {
                    ForEach(rows) { row in
                        KeymapRowView(row: row)
                        SettingsRowDivider()
                    }
                }
            }
            .frame(height: scale.length(Layout.keymapTableHeight))
            .overlay {
                if rows.isEmpty {
                    Text("settings.keymap.noMatches", tableName: "Settings")
                        .uiFont(Typography.settingsHint)
                        .foregroundStyle(palette.secondaryLabel)
                }
            }
        }
        .clipShape(RoundedRectangle(cornerRadius: Layout.Radius.group, style: .continuous))
    }

    private var header: some View {
        HStack {
            Text("settings.keymap.column.action", tableName: "Settings")
            Spacer()
            Text("settings.keymap.column.shortcut", tableName: "Settings")
        }
        .uiFont(Typography.settingsGroupTitle)
        .foregroundStyle(palette.secondaryLabel)
        .padding(.horizontal, scale.length(Layout.settingsRowHorizontalPadding))
        .padding(.vertical, scale.length(Layout.spacingXSmall))
    }
}
