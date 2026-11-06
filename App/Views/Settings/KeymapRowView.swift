import SwiftUI

/// One row of the Settings > Keymap table: the action's name, then its shortcut (dimmed "None" when unbound), with a
/// "fixed" badge for keys Kite does not own.
struct KeymapRowView: View {
    let row: KeymapRow
    @Environment(\.uiScale) private var scale
    @Environment(\.palette) private var palette

    var body: some View {
        HStack(spacing: scale.length(Layout.spacingMedium)) {
            Text(verbatim: row.title)
                .lineLimit(1)
                .truncationMode(.tail)
            Spacer(minLength: scale.length(Layout.spacingLarge))
            if row.isFixed {
                Text("settings.keymap.fixed", tableName: "Settings")
                    .uiFont(Typography.chip)
                    .foregroundStyle(palette.secondaryLabel)
                    .padding(.horizontal, scale.length(Layout.chipHorizontalPadding))
                    .padding(.vertical, scale.length(Layout.chipVerticalPadding))
                    .overlay {
                        Capsule().strokeBorder(palette.separator, lineWidth: Layout.hairlineWidth)
                    }
            }
            Text(verbatim: row.shortcutText)
                .foregroundStyle(row.isUnbound ? palette.secondaryLabel : palette.label)
                .frame(minWidth: scale.length(Layout.keymapShortcutColumnWidth), alignment: .trailing)
        }
        .uiFont(Typography.settingsRowTitle)
        .padding(.horizontal, scale.length(Layout.settingsRowHorizontalPadding))
        .frame(minHeight: scale.length(Layout.keymapRowHeight))
        .accessibilityElement(children: .combine)
    }
}
