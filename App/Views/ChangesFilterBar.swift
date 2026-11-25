import SwiftUI

/// "All changes" / "This session" at the top of the Changes panel (FR-GIT-23), shown only while there is a session
/// target and the project is not a linked worktree (that one gets `ChangesFilterMenu`, G5-C). The navigator's chips
/// (`SidebarNavigatorChipStyle`): the chosen one raised. Buttons never take the keyboard, so a change of target leaves
/// the terminal its focus.
struct ChangesFilterBar: View {
    let choices: [ChangesFilter]
    let selected: ChangesFilter
    /// The base branch a `.base` chip names (`ChangesFilterFitTests` measures three chips).
    var baseBranch = ""
    let select: (ChangesFilter) -> Void

    @Environment(\.uiScale) private var scale
    @Environment(\.palette) private var palette
    @Environment(\.locale) private var locale

    var body: some View {
        HStack(spacing: scale.length(Layout.navigatorChipSpacing)) {
            ForEach(choices) { filter in
                let isSelected = selected == filter
                Button {
                    select(filter)
                } label: {
                    Text(verbatim: ChangesFilterText.title(
                        filter, baseBranch: baseBranch, bundle: LocalizedBundle.bundle(for: locale), locale: locale
                    ))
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
}
