import SwiftUI

/// The expanded rail's header row (spec §1, render 03): "Projects" (11 semibold) on the left and "6 open" (11 regular,
/// pluralised by the string catalog) on the right, both secondary. The rail's own accessibility label already names
/// the list, so the header is one static text element.
struct ProjectRailHeaderView: View {
    private static let table = "ProjectRail"

    let openCount: Int
    @Environment(\.uiScale) private var scale
    @Environment(\.palette) private var palette
    @Environment(\.locale) private var locale

    var body: some View {
        HStack(spacing: 0) {
            Text("projectRail.header.title", tableName: Self.table)
                .uiFont(Typography.railHeaderTitle)
            Spacer(minLength: scale.length(Layout.projectRailRowGlyphsGap))
            Text(String(
                localized: "projectRail.header.openCount", defaultValue: "\(openCount) open", table: Self.table,
                bundle: LocalizedBundle.bundle(for: locale), locale: locale
            ))
            .uiFont(Typography.railHeaderCount)
        }
        .foregroundStyle(palette.secondaryLabel)
        .lineLimit(1)
        .padding(.leading, scale.length(Layout.projectRailHeaderLeadingInset))
        .padding(.trailing, scale.length(Layout.projectRailHeaderTrailingInset))
        .frame(height: scale.length(Layout.projectRailHeaderHeight))
        .accessibilityElement(children: .combine)
    }
}
