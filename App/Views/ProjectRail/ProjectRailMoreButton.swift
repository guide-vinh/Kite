import SwiftUI

/// The overflowing rail's "+N" control (UX2-16), pinned under the scrolling tiles: N is the number of tiles not shown
/// in full (`ProjectRailOverflow`). A click opens the project switcher, which lists every open project. Collapsed: the
/// count in a 32 × 32 footer button; expanded: a footer row "N more projects" with the switcher's glyph. Same plates as
/// the footer controls (`ProjectRailFooterButtonStyle`). Its titles follow the view's `\.locale` (review B m10).
struct ProjectRailMoreButton: View {
    private static let table = "ProjectRail"

    let hiddenCount: Int
    let isExpanded: Bool
    let action: () -> Void
    @Environment(\.uiScale) private var scale
    @Environment(\.locale) private var locale

    var body: some View {
        Button(action: action) {
            if isExpanded {
                ProjectRailFooterRowLabel(symbol: SymbolName.railMoreProjects, title: expandedTitle, trailing: nil)
            } else {
                Text(Self.collapsedTitle(hiddenCount: hiddenCount, locale: locale))
                    .uiFont(Typography.railMoreCount)
                    .lineLimit(1)
                    .minimumScaleFactor(Layout.projectRailInitialsMinimumScale)
            }
        }
        .buttonStyle(ProjectRailFooterButtonStyle(isExpanded: isExpanded))
        .help(Text("projectRail.more.help", tableName: Self.table))
        .accessibilityLabel(expandedTitle)
        .accessibilityHint(Text("projectRail.more.help", tableName: Self.table))
        .padding(.vertical, scale.length(Layout.projectRailFooterSpacing))
    }

    private var expandedTitle: Text {
        Text(Self.expandedTitle(hiddenCount: hiddenCount, locale: locale))
    }

    /// The collapsed control's "+N", in `locale`'s language.
    static func collapsedTitle(hiddenCount: Int, locale: Locale, base: Bundle = .main) -> String {
        String(
            localized: "projectRail.more.count", defaultValue: "+\(hiddenCount)", table: table,
            bundle: LocalizedBundle.bundle(for: locale, in: base), locale: locale
        )
    }

    /// The expanded row's "N more projects" (also the VoiceOver label), in `locale`'s language.
    static func expandedTitle(hiddenCount: Int, locale: Locale, base: Bundle = .main) -> String {
        String(
            localized: "projectRail.more.expanded", defaultValue: "\(hiddenCount) more projects", table: table,
            bundle: LocalizedBundle.bundle(for: locale, in: base), locale: locale
        )
    }
}
