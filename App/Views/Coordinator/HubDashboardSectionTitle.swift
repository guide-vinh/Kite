import SwiftUI

/// A section title with its count ("Waiting for you  2").
struct HubDashboardSectionTitle: View {
    let title: String
    let count: Int
    @Environment(\.uiScale) private var scale
    @Environment(\.palette) private var palette
    @Environment(\.locale) private var locale

    var body: some View {
        HStack(spacing: scale.length(Layout.hubDashboardItemSpacing)) {
            Text(verbatim: title)
            Text(verbatim: count.formatted(.number.locale(locale)))
        }
        .uiFont(Typography.branchPopupSection)
        .foregroundStyle(palette.secondaryLabel)
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isHeader)
    }
}
