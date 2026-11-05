import AppKit
import SwiftUI

/// The fonts and row heights of the sidebar lists (file tree, Changes, Find in Files) and of the tab strip labels
/// (editor and terminal tabs), one token set per `SidebarTextSize` (Settings > Appearance > Sidebar text size).
/// Window roots put the chosen set in the environment (`\.sidebarTypography`, see `AppThemeModifier`).
///
/// Medium is exactly the original look: `Font.body` / `Font.callout` (13 / 12 pt on macOS), SF Mono 11 and the
/// 24 / 28 / 22 / 26 pt rows. Small and Large follow macOS's own sidebar sizes (11 and 15 pt text); their rows are the
/// Medium rows scaled by the body size ratio (11 / 13, 15 / 13), rounded to whole points.
struct SidebarTypography: Equatable, Sendable {
    /// Names in tree and change rows, a Find in Files result's file name.
    let body: Font
    /// A change's folder, a Find in Files result line and notice, tab labels.
    let secondary: Font
    /// A Find in Files result's line number.
    let lineNumber: Font
    /// The point size of `body` (for layout checks).
    let bodyPointSize: CGFloat
    /// The point size of `secondary` (for layout checks).
    let secondaryPointSize: CGFloat
    /// Height of one file tree row.
    let treeRowHeight: CGFloat
    /// Height of one git change row.
    let changeRowHeight: CGFloat
    /// Height of one Find in Files result line row (and of a file's "more results" notice).
    let findResultRowHeight: CGFloat
    /// Height of one Find in Files file header row.
    let findFileRowHeight: CGFloat

    /// Point size of an editor tab chip's title (Floating Glass spec §6: 12.5 at Medium).
    let tabTitlePointSize: CGFloat
    /// Point size of a terminal pill's title (12 at Medium).
    let pillTitlePointSize: CGFloat

    /// An editor tab chip's title: medium weight on the selected chip, italic for the preview tab (as in VS Code).
    func tabTitle(selected: Bool, isPreview: Bool) -> Font {
        let font = Font.system(size: tabTitlePointSize, weight: selected ? .medium : .regular)
        return isPreview ? font.italic() : font
    }

    /// A terminal pill's title: medium weight on the selected pill.
    func pillTitle(selected: Bool) -> Font {
        Font.system(size: pillTitlePointSize, weight: selected ? .medium : .regular)
    }

    /// The token set of `size`.
    static func tokens(for size: SidebarTextSize) -> SidebarTypography {
        switch size {
        case .small: small
        case .medium: medium
        case .large: large
        }
    }

    /// Small: 11 pt names, 10 pt secondary text, SF Mono 10.
    static let small = SidebarTypography(
        body: .system(size: 11),
        secondary: .system(size: 10),
        lineNumber: .system(size: 10, design: .monospaced),
        bodyPointSize: 11,
        secondaryPointSize: 10,
        treeRowHeight: 20,
        changeRowHeight: 24,
        findResultRowHeight: 19,
        findFileRowHeight: 22,
        tabTitlePointSize: 10.5,
        pillTitlePointSize: 10
    )

    /// Medium (default): the original fonts and row heights.
    static let medium = SidebarTypography(
        body: Typography.body,
        secondary: Typography.callout,
        lineNumber: Typography.monoSmall,
        bodyPointSize: NSFont.preferredFont(forTextStyle: .body).pointSize,
        secondaryPointSize: NSFont.preferredFont(forTextStyle: .callout).pointSize,
        treeRowHeight: Layout.treeRowHeight,
        changeRowHeight: Layout.changeRowHeight,
        findResultRowHeight: Layout.findResultRowHeight,
        findFileRowHeight: Layout.findFileRowHeight,
        tabTitlePointSize: 12.5,
        pillTitlePointSize: 12
    )

    /// Large: 15 pt names, 14 pt secondary text, SF Mono 13.
    static let large = SidebarTypography(
        body: .system(size: 15),
        secondary: .system(size: 14),
        lineNumber: .system(size: 13, design: .monospaced),
        bodyPointSize: 15,
        secondaryPointSize: 14,
        treeRowHeight: 28,
        changeRowHeight: 32,
        findResultRowHeight: 25,
        findFileRowHeight: 30,
        tabTitlePointSize: 14.5,
        pillTitlePointSize: 14
    )
}
