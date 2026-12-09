import SwiftUI

/// A section header (Kite Sky): the title in 11 pt semibold, uppercase, tracked, secondary; then, when given, its count
/// as plain secondary text right after the title. Used by the Changes sections and the Welcome "Recent Projects".
struct SectionHeaderView: View {
    let title: Text
    var count: Int?
    @Environment(\.uiScale) private var scale
    @Environment(\.palette) private var palette

    init(title: Text, count: Int? = nil) {
        self.title = title
        self.count = count
    }

    init(title: String, count: Int?) {
        self.init(title: Text(verbatim: title), count: count)
    }

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: scale.length(Layout.rowInnerSpacing)) {
            title
                .uiFont(Typography.sectionHeader)
                .tracking(Layout.sectionHeaderTracking)
                .textCase(.uppercase)
            if let count {
                Text(count, format: .number)
                    .uiFont(Typography.sectionCount)
                    .monospacedDigit()
            }
            Spacer(minLength: 0)
        }
        .foregroundStyle(palette.secondaryLabel)
        .lineLimit(1)
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isHeader)
    }
}
