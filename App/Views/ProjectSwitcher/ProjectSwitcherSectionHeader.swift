import SwiftUI

/// A section's header in the project quick switcher, as Search Everywhere's: 11 semibold `SecondaryLabel`, 24 pt.
struct ProjectSwitcherSectionHeader: View {
    let kind: ProjectSwitcherSection.Kind
    @Environment(\.uiScale) private var scale
    @Environment(\.palette) private var palette

    var body: some View {
        title
            .uiFont(Typography.sectionHeader)
            .foregroundStyle(palette.secondaryLabel)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, scale.length(Layout.popupRowContentInset))
            .frame(height: scale.length(Layout.searchEverywhereSectionHeaderHeight))
            .accessibilityAddTraits(.isHeader)
    }

    private var title: Text {
        switch kind {
        case .open: Text("projectSwitcher.section.open")
        case .recent: Text("projectSwitcher.section.recent")
        }
    }
}
