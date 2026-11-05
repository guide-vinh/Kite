import SwiftUI

/// The sidebar's navigator row (Floating Glass spec §2, handoff 6): exactly two chips, Files and Changes, the second
/// with the changed-file count badge. No search item and no search button (Find in Files is keyboard only). The chip of
/// the current sidebar view is raised, with its glyph in `AccentColor`; while Find in Files shows, neither is.
struct SidebarNavigatorView: View {
    @Binding var selection: SidebarTab
    /// Changed files in the repository (0: no badge).
    let changedFileCount: Int

    @Environment(\.locale) private var locale

    var body: some View {
        HStack(spacing: Layout.navigatorChipSpacing) {
            ForEach(SidebarNavigatorItem.allCases, id: \.self) { item in
                Button {
                    selection = item.tab
                } label: {
                    SidebarNavigatorChipLabel(
                        item: item, isSelected: isSelected(item), badge: badge(for: item)
                    )
                }
                .buttonStyle(SidebarNavigatorChipStyle(isSelected: isSelected(item)))
                .accessibilityLabel(Text(verbatim: accessibilityTitle(item)))
                .accessibilityAddTraits(isSelected(item) ? .isSelected : [])
            }
            Spacer(minLength: 0)
        }
        .padding(.horizontal, Layout.sidebarNavigatorInset)
        .padding(.bottom, Layout.navigatorBottomPadding)
        .accessibilityElement(children: .contain)
        .accessibilityLabel(Text("sidebar.tab.label", tableName: "Workspace"))
    }

    private func isSelected(_ item: SidebarNavigatorItem) -> Bool {
        SidebarNavigatorItem.item(for: selection) == item
    }

    private func badge(for item: SidebarNavigatorItem) -> String? {
        guard item == .changes, changedFileCount > 0 else {
            return nil
        }
        return CountFormatting.text(changedFileCount, locale: locale)
    }

    /// "Files", "Changes", "Changes (9)".
    private func accessibilityTitle(_ item: SidebarNavigatorItem) -> String {
        switch item {
        case .files: String(localized: "sidebar.tab.files", table: "Workspace", locale: locale)
        case .changes: ChangesTabTitle.text(count: changedFileCount, locale: locale)
        }
    }
}
