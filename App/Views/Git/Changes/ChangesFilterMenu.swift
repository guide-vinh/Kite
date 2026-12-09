import SwiftUI

/// What a linked worktree's Changes panel lists (G5-C): a compact pull-down at the top of the panel, its visible title
/// the current choice ("All changes", "This session", "Against main"), its menu every choice with the current one
/// checked. Three chips do not fit the narrowest sidebar at Extra Large (`ChangesFilterFitTests`), so a worktree gets
/// this instead of `ChangesFilterBar`. It never takes the keyboard, so a change of choice leaves the terminal its
/// focus.
struct ChangesFilterMenu: View {
    let choices: [ChangesFilter]
    let selected: ChangesFilter
    let baseBranch: String
    let select: (ChangesFilter) -> Void

    @Environment(\.uiScale) private var scale
    @Environment(\.palette) private var palette
    @Environment(\.locale) private var locale

    var body: some View {
        HStack(spacing: 0) {
            Menu {
                Picker(selection: selection) {
                    ForEach(choices) { filter in
                        Text(verbatim: title(of: filter)).tag(filter)
                    }
                } label: {
                    EmptyView()
                }
                .pickerStyle(.inline)
                .labelsHidden()
            } label: {
                label
            }
            .menuStyle(.button)
            .buttonStyle(SidebarNavigatorChipStyle(isSelected: true))
            .menuIndicator(.hidden)
            .focusable(false)
            // SwiftUI drops a label set on the `Menu` itself (an assistive app read only the current choice), so the
            // pull-down is wrapped in one element named as the chips' row is, its value the current choice. The
            // combined element is a button (not a menu button) whose press still opens the menu.
            .accessibilityElement(children: .combine)
            .accessibilityLabel(Text(verbatim: ChangesFilterText.label(bundle: bundle, locale: locale)))
            .accessibilityValue(Text(verbatim: title(of: selected)))
            Spacer(minLength: 0)
        }
        .padding(.horizontal, scale.length(Layout.sidebarNavigatorInset))
        .padding(.bottom, scale.length(Layout.navigatorBottomPadding))
    }

    private var label: some View {
        HStack(spacing: scale.length(Layout.navigatorChipInnerGap)) {
            Text(verbatim: title(of: selected))
                .uiFont(Typography.navigatorLabel(selected: true))
                .foregroundStyle(palette.label)
                .lineLimit(1)
                .truncationMode(.middle)
            Image(systemName: SymbolName.changesFilterMenu)
                .font(.system(size: scale.length(Layout.changesFilterChevronSize), weight: .semibold))
                .foregroundStyle(palette.secondaryLabel)
        }
    }

    private var selection: Binding<ChangesFilter> {
        Binding(get: { selected }, set: { select($0) })
    }

    private var bundle: Bundle {
        LocalizedBundle.bundle(for: locale)
    }

    private func title(of filter: ChangesFilter) -> String {
        ChangesFilterText.title(filter, baseBranch: baseBranch, bundle: bundle, locale: locale)
    }
}
