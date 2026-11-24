import SwiftUI

/// The sidebar's navigator row (Floating Glass spec §2, handoff 6): exactly three chips, Files, Changes and Run (step
/// 47), the second with the changed-file count badge. No search item and no search button (Find in Files is a popup,
/// step 25). The
/// chip of the current sidebar view is raised, with its glyph in `AccentColor`.
struct SidebarNavigatorView: View {
    @Binding var selection: SidebarTab
    /// The changed files (a file both staged and modified counts once; 0: no badge), as on the rail tile.
    let changedFileCount: Int

    @Environment(\.uiScale) private var scale
    @Environment(\.locale) private var locale

    var body: some View {
        // The regular row at any size where it fits (so Medium keeps its chips), tighter only when it would be cut.
        ViewThatFits(in: .horizontal) {
            SidebarNavigatorRow(
                selection: $selection, badge: badge, isCompact: false, accessibilityTitle: accessibilityTitle
            )
            SidebarNavigatorRow(
                selection: $selection, badge: badge, isCompact: true, accessibilityTitle: accessibilityTitle
            )
        }
        .padding(.bottom, scale.length(Layout.navigatorBottomPadding))
        .accessibilityElement(children: .contain)
        .accessibilityLabel(Text("sidebar.tab.label", tableName: "Workspace"))
    }

    /// The Changes chip's count (nil: no badge).
    private var badge: String? {
        guard changedFileCount > 0 else {
            return nil
        }
        return CountFormatting.text(changedFileCount, locale: locale)
    }

    /// "Files", "Changes", "Changes (9)", "Run".
    private func accessibilityTitle(_ item: SidebarNavigatorItem) -> String {
        switch item {
        case .files, .run, .sessions: item.title(in: locale)
        case .changes:
            ChangesTabTitle.text(count: changedFileCount, bundle: LocalizedBundle.bundle(for: locale), locale: locale)
        }
    }
}
