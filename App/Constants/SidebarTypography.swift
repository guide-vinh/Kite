import AppKit
import SwiftUI

/// The fonts and row heights of the sidebar lists (file tree, Changes, Find in Files) and of the tab strip labels
/// (editor and terminal tabs), one token set per `SidebarTextSize` (Settings > Appearance > Sidebar text size), scaled
/// by the UI text size (`UIScale`; the two compose, ADR 0036). Window roots put the chosen set in the environment
/// (`\.sidebarTypography`, see `AppThemeModifier`).
///
/// Medium × Medium is exactly the original look: `Font.body` / `Font.callout` (13 / 12 pt on macOS), SF Mono 11 and
/// the 24 / 24 / 22 / 26 pt rows. Small and Large follow macOS's own sidebar sizes (11 and 15 pt text); their rows are
/// the Medium rows scaled by the body size ratio (11 / 13, 15 / 13), rounded to whole points.
struct SidebarTypography: Equatable, Sendable {
    /// Names in tree and change rows, a Find in Files result's file name.
    let bodyFont: FontToken
    /// A change's folder, a Find in Files result line and notice.
    let secondaryFont: FontToken
    /// A Find in Files result's line number.
    let lineNumberFont: FontToken
    let treeRow: ScalableLength
    let changeRow: ScalableLength
    let findResultRow: ScalableLength
    let findFileRow: ScalableLength
    /// Medium point size of an editor tab chip's title (Floating Glass spec §6: 12.5 at Medium).
    let tabTitleSize: CGFloat
    /// Medium point size of a terminal pill's title (12 at Medium).
    let pillTitleSize: CGFloat
    /// The UI text size the set is drawn at.
    let scale: UIScale

    var body: Font {
        scale.font(bodyFont)
    }

    var secondary: Font {
        scale.font(secondaryFont)
    }

    var lineNumber: Font {
        scale.font(lineNumberFont)
    }

    /// The point size of `body` (for layout checks).
    var bodyPointSize: CGFloat {
        scale.textSize(bodyFont.size)
    }

    /// The point size of `secondary` (for layout checks).
    var secondaryPointSize: CGFloat {
        scale.textSize(secondaryFont.size)
    }

    /// Height of one file tree row.
    var treeRowHeight: CGFloat {
        scale.length(treeRow)
    }

    /// Height of one git change row.
    var changeRowHeight: CGFloat {
        scale.length(changeRow)
    }

    /// Height of one Find in Files result line row (and of a file's "more results" notice).
    var findResultRowHeight: CGFloat {
        scale.length(findResultRow)
    }

    /// Height of one Find in Files file header row.
    var findFileRowHeight: CGFloat {
        scale.length(findFileRow)
    }

    /// Point size of an editor tab chip's title.
    var tabTitlePointSize: CGFloat {
        scale.textSize(tabTitleSize)
    }

    /// Point size of a terminal pill's title.
    var pillTitlePointSize: CGFloat {
        scale.textSize(pillTitleSize)
    }

    /// An editor tab chip's title: medium weight on the selected chip, italic for the preview tab (as in VS Code).
    func tabTitle(selected: Bool, isPreview: Bool) -> Font {
        scale.font(FontToken(size: tabTitleSize, weight: selected ? .medium : .regular, italic: isPreview))
    }

    /// A terminal pill's title: medium weight on the selected pill.
    func pillTitle(selected: Bool) -> Font {
        scale.font(FontToken(size: pillTitleSize, weight: selected ? .medium : .regular))
    }

    /// The token set of `size` at the UI text size `scale`.
    static func tokens(for size: SidebarTextSize, scale: UIScale = .medium) -> SidebarTypography {
        let set: SidebarTypography = switch size {
        case .small: small
        case .medium: medium
        case .large: large
        }
        return set.scaled(scale)
    }

    /// The same set drawn at `scale`.
    private func scaled(_ scale: UIScale) -> SidebarTypography {
        SidebarTypography(
            bodyFont: bodyFont, secondaryFont: secondaryFont, lineNumberFont: lineNumberFont,
            treeRow: treeRow, changeRow: changeRow, findResultRow: findResultRow, findFileRow: findFileRow,
            tabTitleSize: tabTitleSize, pillTitleSize: pillTitleSize, scale: scale
        )
    }

    /// Small: 11 pt names, 10 pt secondary text, SF Mono 10.
    static let small = SidebarTypography(
        bodyFont: FontToken(size: 11),
        secondaryFont: FontToken(size: 10),
        lineNumberFont: FontToken(size: 10, design: .monospaced),
        treeRow: 20,
        changeRow: 20,
        findResultRow: 19,
        findFileRow: 22,
        tabTitleSize: 10.5,
        pillTitleSize: 10,
        scale: .medium
    )

    /// Medium (default): the original fonts and row heights.
    static let medium = SidebarTypography(
        bodyFont: .style(.body),
        secondaryFont: .style(.callout),
        lineNumberFont: Typography.monoSmall,
        treeRow: Layout.treeRowHeight,
        changeRow: Layout.changeRowHeight,
        findResultRow: Layout.findResultRowHeight,
        findFileRow: Layout.findFileRowHeight,
        tabTitleSize: TypeRamp.tab,
        pillTitleSize: TypeRamp.small,
        scale: .medium
    )

    /// Large: 15 pt names, 14 pt secondary text, SF Mono 13.
    static let large = SidebarTypography(
        bodyFont: FontToken(size: 15),
        secondaryFont: FontToken(size: 14),
        lineNumberFont: FontToken(size: 13, design: .monospaced),
        treeRow: 28,
        changeRow: 28,
        findResultRow: 25,
        findFileRow: 30,
        tabTitleSize: 14.5,
        pillTitleSize: 14,
        scale: .medium
    )
}
