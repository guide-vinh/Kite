import SwiftUI

/// The read-only shortcut table of Settings > Keymap: a header (Action, Shortcut), then one row per action in a
/// scrolling list as tall as its rows, up to `Layout.keymapTableHeight`: a filter that leaves a few rows shortens the
/// box, so it ends with its content inside the window (brief 41 B1). It sits inside a `SettingsGroup`, whose card box
/// draws its background and edge.
struct KeymapTableView: View {
    let rows: [KeymapRow]
    @Environment(\.uiScale) private var scale
    @Environment(\.palette) private var palette
    /// The laid-out height of every row (measured: rows grow with the text size); `nil` before the first layout.
    @State private var rowsHeight: CGFloat?

    var body: some View {
        VStack(spacing: 0) {
            header
            SettingsRowDivider()
            ScrollView {
                // Not lazy: the real height of the list (a few dozen rows) sizes the table.
                VStack(spacing: 0) {
                    ForEach(rows) { row in
                        KeymapRowView(row: row)
                        SettingsRowDivider()
                    }
                }
                .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { rowsHeight = $0 }
            }
            .scrollBounceBehavior(.basedOnSize)
            .frame(height: listHeight)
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

    /// The rows' height, at most the table's maximum; one row's height when nothing matches (room for the notice).
    private var listHeight: CGFloat {
        let oneRow = scale.length(Layout.keymapRowHeight)
        guard !rows.isEmpty else {
            return oneRow
        }
        return min(rowsHeight ?? CGFloat(rows.count) * oneRow, scale.length(Layout.keymapTableHeight))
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
