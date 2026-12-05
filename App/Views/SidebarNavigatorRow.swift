import SwiftUI

/// The navigator's row of chips: `isCompact` tightens the badge and keeps only the selected chip's label (step 47)
/// when the regular row would be cut (see `SidebarNavigatorView`). The row is only inset on its leading side: the
/// Spacer takes the rest, and a measured
/// natural width is then the chips' real right edge, not that edge plus an inset.
struct SidebarNavigatorRow: View {
    @Binding var selection: SidebarTab
    let badge: String?
    let isCompact: Bool
    let accessibilityTitle: (SidebarNavigatorItem) -> String

    @Environment(\.uiScale) private var scale

    var body: some View {
        HStack(spacing: scale.length(Layout.navigatorChipSpacing)) {
            ForEach(SidebarNavigatorItem.allCases, id: \.self) { item in
                Button {
                    selection = item.tab
                } label: {
                    SidebarNavigatorChipLabel(
                        item: item, isSelected: isSelected(item), badge: item == .changes ? badge : nil,
                        isCompact: isCompact
                    )
                }
                .buttonStyle(SidebarNavigatorChipStyle(isSelected: isSelected(item)))
                .keyboardStopAccessibility(label: Text(verbatim: accessibilityTitle(item))) {
                    selection = item.tab
                }
                // The compact row shows only the selected chip's label (step 47): the others name themselves here.
                .help(isCompact && !isSelected(item) ? Text(verbatim: accessibilityTitle(item)) : Text(verbatim: ""))
                .accessibilityAddTraits(isSelected(item) ? .isSelected : [])
            }
            Spacer(minLength: 0)
        }
        .padding(.leading, scale.length(Layout.sidebarNavigatorInset))
    }

    private func isSelected(_ item: SidebarNavigatorItem) -> Bool {
        SidebarNavigatorItem.item(for: selection) == item
    }
}
