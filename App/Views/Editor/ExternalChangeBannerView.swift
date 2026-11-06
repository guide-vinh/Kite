import SwiftUI

/// The non-modal "This file changed on disk" bar over the editor, shown when another program changed the open file
/// while it had unsaved changes: Reload (take the disk copy) or Keep Mine (keep editing; the next save overwrites).
/// Built from the calm notice `BannerStyle` with its own glyph; `BannerView` itself is unchanged.
struct ExternalChangeBannerView: View {
    let reload: () -> Void
    let keepMine: () -> Void

    @Environment(\.uiScale) private var scale
    @Environment(\.palette) private var palette

    private var style: BannerStyle {
        let notice = BannerStyle.notice(palette)
        return BannerStyle(
            systemImage: SymbolName.changedOnDisk,
            iconColor: notice.iconColor,
            textColor: notice.textColor,
            background: notice.background,
            border: notice.border,
            shape: notice.shape,
            font: notice.font
        )
    }

    var body: some View {
        HStack(alignment: .center, spacing: scale.length(Layout.spacingMedium)) {
            Image(systemName: style.systemImage)
                .foregroundStyle(style.iconColor)
                .accessibilityHidden(true)
            Text("editor.banner.changedOnDisk", tableName: "Editor")
                .foregroundStyle(style.textColor ?? palette.label)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, alignment: .leading)
            Button(action: reload) {
                Text("editor.banner.reload", tableName: "Editor")
            }
            Button(action: keepMine) {
                Text("editor.banner.keepMine", tableName: "Editor")
            }
        }
        .uiFont(style.font)
        .controlSize(.small)
        .padding(.horizontal, scale.length(Layout.spacingLarge))
        .padding(.vertical, scale.length(Layout.spacingXSmall))
        .frame(minHeight: scale.length(Layout.barMinHeight))
        .background(style.background)
        .accessibilityElement(children: .contain)
    }
}
