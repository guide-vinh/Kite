import SwiftUI

/// One 34 pt row of the Get Info card: the key (12 pt, secondary) in a fixed-width column, then the value (13 pt
/// body, primary, selectable).
struct InfoRowView: View {
    let key: Text
    let value: Text
    @Environment(\.uiScale) private var scale
    @Environment(\.palette) private var palette

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 0) {
            key
                .uiFont(Typography.infoKey)
                .foregroundStyle(palette.secondaryLabel)
                .lineLimit(1)
                .frame(width: scale.length(Layout.cardKeyColumnWidth), alignment: .leading)
            value
                .uiFont(Typography.body)
                .foregroundStyle(palette.label)
                .lineLimit(1)
                .truncationMode(.middle)
                .textSelection(.enabled)
                .frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(.horizontal, scale.length(Layout.cardRowHorizontalPadding))
        .frame(minHeight: scale.length(Layout.cardRowHeight))
    }
}
