import SwiftUI

/// The non-modal "This file changed on disk" bar over the editor, shown when another program changed the open file
/// while it had unsaved changes: Reload (take the disk copy) or Keep Mine (keep editing; the next save overwrites).
/// Built from the calm notice `BannerStyle` with its own glyph; `BannerView` itself is unchanged.
struct ExternalChangeBannerView: View {
    let reload: () -> Void
    let keepMine: () -> Void

    private static let style = BannerStyle(
        systemImage: SymbolName.changedOnDisk,
        iconColor: BannerStyle.notice.iconColor,
        textColor: BannerStyle.notice.textColor,
        background: BannerStyle.notice.background,
        border: BannerStyle.notice.border,
        shape: BannerStyle.notice.shape,
        font: BannerStyle.notice.font
    )

    var body: some View {
        HStack(alignment: .center, spacing: Layout.spacingMedium) {
            Image(systemName: Self.style.systemImage)
                .foregroundStyle(Self.style.iconColor)
                .accessibilityHidden(true)
            Text("editor.banner.changedOnDisk", tableName: "Editor")
                .foregroundStyle(Self.style.textColor ?? Palette.label)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, alignment: .leading)
            Button(action: reload) {
                Text("editor.banner.reload", tableName: "Editor")
            }
            Button(action: keepMine) {
                Text("editor.banner.keepMine", tableName: "Editor")
            }
        }
        .font(Self.style.font)
        .controlSize(.small)
        .padding(.horizontal, Layout.spacingLarge)
        .padding(.vertical, Layout.spacingXSmall)
        .frame(minHeight: Layout.barMinHeight)
        .background(Self.style.background)
        .accessibilityElement(children: .contain)
    }
}
