import SwiftUI

/// "All changes" / "This session" at the top of the Changes panel (FR-GIT-23), shown only while there is a session
/// target. The navigator's chips (`SidebarNavigatorChipStyle`): the chosen one raised. Buttons never take the
/// keyboard, so a change of target leaves the terminal its focus.
struct ChangesFilterBar: View {
    let sessionChanges: SessionChangesViewModel

    @Environment(\.uiScale) private var scale
    @Environment(\.palette) private var palette

    var body: some View {
        HStack(spacing: scale.length(Layout.navigatorChipSpacing)) {
            ForEach(ChangesFilter.allCases) { filter in
                let isSelected = sessionChanges.filter == filter
                Button {
                    sessionChanges.select(filter)
                } label: {
                    title(of: filter)
                        .uiFont(Typography.navigatorLabel(selected: isSelected))
                        .foregroundStyle(isSelected ? palette.label : palette.secondaryLabel)
                        .lineLimit(1)
                        .fixedSize()
                }
                .buttonStyle(SidebarNavigatorChipStyle(isSelected: isSelected))
                .focusable(false)
                .accessibilityAddTraits(isSelected ? .isSelected : [])
            }
            Spacer(minLength: 0)
        }
        .padding(.leading, scale.length(Layout.sidebarNavigatorInset))
        .padding(.bottom, scale.length(Layout.navigatorBottomPadding))
        .accessibilityElement(children: .contain)
        .accessibilityLabel(Text("git.session.filter.label", tableName: "Git"))
    }

    private func title(of filter: ChangesFilter) -> Text {
        switch filter {
        case .all: Text("git.session.filter.all", tableName: "Git")
        case .session: Text("git.session.filter.session", tableName: "Git")
        }
    }
}
