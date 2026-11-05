import SwiftUI

/// One row of the Settings > Keymap table: the action's name, then its shortcut (dimmed "None" when unbound), with a
/// "fixed" badge for keys Kite does not own.
struct KeymapRowView: View {
    let row: KeymapRow
    @Environment(\.palette) private var palette

    var body: some View {
        HStack(spacing: Layout.spacingMedium) {
            Text(verbatim: row.title)
                .lineLimit(1)
                .truncationMode(.tail)
            Spacer(minLength: Layout.spacingLarge)
            if row.isFixed {
                Text("settings.keymap.fixed", tableName: "Settings")
                    .font(Typography.chip)
                    .foregroundStyle(palette.secondaryLabel)
                    .padding(.horizontal, Layout.chipHorizontalPadding)
                    .padding(.vertical, Layout.chipVerticalPadding)
                    .overlay {
                        Capsule().strokeBorder(palette.separator, lineWidth: Layout.hairlineWidth)
                    }
            }
            Text(verbatim: row.shortcutText)
                .foregroundStyle(row.isUnbound ? palette.secondaryLabel : palette.label)
                .frame(minWidth: Layout.keymapShortcutColumnWidth, alignment: .trailing)
        }
        .font(Typography.settingsRowTitle)
        .padding(.horizontal, Layout.settingsRowHorizontalPadding)
        .frame(minHeight: Layout.keymapRowHeight)
        .accessibilityElement(children: .combine)
    }
}
