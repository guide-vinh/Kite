import SwiftUI

/// The Get Info card: `CardBackground`, 10 pt radius, 1 pt `Separator` border; one 34 pt `InfoRowView` per detail,
/// with hairlines between rows inset 14 pt from the card's edges.
struct InfoCardView: View {
    let rows: [(key: Text, value: Text)]
    @Environment(\.uiScale) private var scale
    @Environment(\.palette) private var palette

    var body: some View {
        VStack(spacing: 0) {
            ForEach(rows.indices, id: \.self) { index in
                if index > 0 {
                    palette.separator
                        .frame(height: Layout.hairlineWidth)
                        .padding(.horizontal, scale.length(Layout.cardHairlineInset))
                }
                InfoRowView(key: rows[index].key, value: rows[index].value)
            }
        }
        .background(palette.cardBackground, in: shape)
        .overlay {
            shape.strokeBorder(palette.separator, lineWidth: Layout.hairlineWidth)
        }
    }

    private var shape: RoundedRectangle {
        RoundedRectangle(cornerRadius: Layout.Radius.panel)
    }
}
