import SwiftUI

/// Search Everywhere's tabs under the field: All, Files, Actions, Settings; the selected one on the selection fill.
/// Tab / ⇧Tab in the field switch them too (`QuickOpenField`).
struct SearchEverywhereTabBar: View {
    let selection: SearchEverywhereTab
    let select: (SearchEverywhereTab) -> Void
    @Environment(\.palette) private var palette

    var body: some View {
        HStack(spacing: Layout.spacingXSmall) {
            ForEach(SearchEverywhereTab.allCases, id: \.self) { tab in
                tabButton(tab)
            }
            Spacer(minLength: 0)
        }
        .padding(.horizontal, Layout.spacingLarge)
        .frame(height: Layout.searchEverywhereTabBarHeight)
        .accessibilityElement(children: .contain)
    }

    private func tabButton(_ tab: SearchEverywhereTab) -> some View {
        let isSelected = tab == selection
        return Button {
            select(tab)
        } label: {
            Text(verbatim: tab.title())
                .font(Typography.callout)
                .foregroundStyle(isSelected ? palette.onSelection : palette.secondaryLabel)
                .padding(.horizontal, Layout.spacingMedium)
                .padding(.vertical, Layout.spacingXXSmall)
                .background {
                    if isSelected {
                        RoundedRectangle(cornerRadius: Layout.insetCornerRadius)
                            .fill(palette.selectionFill)
                    }
                }
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(isSelected ? [.isSelected] : [])
    }
}
