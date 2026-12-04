import SwiftUI

/// The bar over the editor when the open file was deleted on disk (the text is kept): Save writes it again as a new
/// file (`EditorViewModel.recreate`), Close closes the tab (asking first when it has unsaved changes). Built like the
/// "changed on disk" bar (`ExternalChangeBannerView`) from the calm notice `BannerStyle` with the trash glyph.
struct DeletedOnDiskBannerView: View {
    let message: String
    let save: () -> Void
    let close: () -> Void

    @Environment(\.uiScale) private var scale
    @Environment(\.palette) private var palette

    var body: some View {
        let style = BannerStyle.notice(palette)
        HStack(alignment: .center, spacing: scale.length(Layout.spacingMedium)) {
            Image(systemName: SymbolName.deletedOnDisk)
                .foregroundStyle(style.iconColor)
                .accessibilityHidden(true)
            Text(verbatim: message)
                .foregroundStyle(style.textColor ?? palette.label)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, alignment: .leading)
            Button(action: save) {
                Text("editor.banner.save", tableName: "Editor")
            }
            Button(action: close) {
                Text("editor.banner.close", tableName: "Editor")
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
