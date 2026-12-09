import SwiftUI

/// Search Everywhere's scope chips under the field: All, Files, Actions, Settings. The selected one is the Find option
/// toggles' "on" chip (`PopupScopeChipStyle`: `AccentSoft` plate, `AccentText` 12 pt semibold, radius 7, 22 pt high);
/// the others are `SecondaryLabel`. Tab / ⇧Tab in the field switch them too (`QuickOpenField`).
struct SearchEverywhereTabBar: View {
    let selection: SearchEverywhereTab
    let select: (SearchEverywhereTab) -> Void
    @Environment(\.uiScale) private var scale
    @Environment(\.palette) private var palette

    var body: some View {
        HStack(spacing: scale.length(Layout.spacingXSmall)) {
            ForEach(SearchEverywhereTab.allCases, id: \.self) { tab in
                tabButton(tab)
            }
            Spacer(minLength: 0)
        }
        .padding(.horizontal, scale.length(Layout.spacingLarge))
        .frame(height: scale.length(Layout.searchEverywhereTabBarHeight))
        .accessibilityElement(children: .contain)
    }

    private func tabButton(_ tab: SearchEverywhereTab) -> some View {
        let isSelected = tab == selection
        let shape = RoundedRectangle(cornerRadius: Layout.Radius.chip, style: .continuous)
        return Button {
            select(tab)
        } label: {
            Text(verbatim: tab.title())
                .uiFont(isSelected ? Typography.popupScopeSelected : Typography.popupScope)
                .foregroundStyle(palette.asset(PopupScopeChipStyle.label(isSelected: isSelected)))
                .padding(.horizontal, scale.length(Layout.spacingMedium))
                .frame(height: scale.length(Layout.searchEverywhereScopeHeight))
                .background {
                    if let fill = PopupScopeChipStyle.fill(isSelected: isSelected) {
                        shape.fill(palette.asset(fill))
                    }
                }
                .contentShape(shape)
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(isSelected ? [.isSelected] : [])
    }
}
