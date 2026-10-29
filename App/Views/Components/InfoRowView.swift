import SwiftUI

/// One row of a Get Info grid: the key (callout, secondary, trailing-aligned) and its value (body). Use inside a
/// `Grid`.
struct InfoRowView: View {
    let key: Text
    let value: Text

    var body: some View {
        GridRow(alignment: .firstTextBaseline) {
            key
                .font(Typography.callout)
                .foregroundStyle(Palette.secondaryLabel)
                .gridColumnAlignment(.trailing)
            value
                .font(Typography.body)
                .textSelection(.enabled)
                .gridColumnAlignment(.leading)
        }
    }
}
