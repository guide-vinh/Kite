import AppKit
@testable import Kite
import SwiftUI
import Testing

/// The Large sidebar text size still fits the smallest layout (`Layout.windowMinWidth` × `windowMinHeight`, sidebar at
/// `Layout.sidebarMinWidth`) in Vietnamese: the measured width of each label in the Large font, plus the fixed parts
/// of its row (indent, chevron, icon, gaps, badge), is at most the width a sidebar list row really gets; every Large
/// line fits its row height; the navigator (not scaled) keeps room for its labels; chip and pill titles fit their
/// chips. The Medium set is today's look exactly.
@MainActor
struct SidebarLargeTextLayoutTests {
    private static let large = SidebarTypography.large
    /// The tree depth of the checked rows (inside a top-level folder).
    private static let treeDepth = 1
    /// The least a submodule row's name keeps beside the localized tag at the narrowest sidebar: two characters and
    /// the ellipsis (measured: 44 pt of room at Large, about four characters; the name is the user's, the tag is the
    /// label that must not be clipped).
    private static let minimumNameRoomSample = "Sw…"

    /// The Vietnamese labels of the rows: the default names of New File / New Folder (`Workspace` table).
    private func vietnameseNames() throws -> [String] {
        let bundle = try LocalizationBundle.bundle(for: "vi")
        return ["nameSheet.newFile.title", "nameSheet.newFolder.title"].map {
            bundle.localizedString(forKey: $0, value: nil, table: "Workspace")
        }
    }

    private func vietnamese(_ key: String, table: String) throws -> String {
        try LocalizationBundle.bundle(for: "vi").localizedString(forKey: key, value: nil, table: table)
    }

    /// The natural size of `text` drawn in `font` by SwiftUI.
    private func size(of text: String, font: Font) -> NSSize {
        NSHostingView(rootView: Text(verbatim: text).font(font).lineLimit(1).fixedSize()).fittingSize
    }

    /// The width SwiftUI gives a row of a sidebar list (as the tree and Changes lists set it up) in a sidebar at
    /// its minimum width.
    private func sidebarRowWidth() async throws -> CGFloat {
        let probe = NSView()
        let list = List {
            Color.clear
                .frame(maxWidth: .infinity, minHeight: Self.large.treeRowHeight)
                .background(FrameProbe(view: probe))
                .listRowInsets(Layout.sidebarRowInsets)
        }
        .listStyle(.sidebar)
        .environment(\.sidebarRowSize, .small)
        let size = NSSize(width: Layout.sidebarMinWidth, height: Layout.windowMinHeight.base)
        let window = HostingWindowFactory.makeWindow(with: list, size: size)
        defer { window.close() }
        _ = await Poll.until {
            window.layoutIfNeeded()
            return probe.frame.width > 0
        }
        let width = probe.frame.width
        try #require(width > 0 && width <= CGFloat(Layout.sidebarMinWidth))
        return width
    }

    /// The Vietnamese default names at the first nesting level (a file or folder inside a top-level folder) fit whole.
    /// Deeper or longer names tail-truncate with the full name as tooltip, exactly as at Medium (file names are the
    /// user's, not labels).
    @Test func treeRowsFitAtTheNarrowestSidebar() async throws {
        let available = try await sidebarRowWidth()
        let fixed = CGFloat(Self.treeDepth) * Layout.treeIndentPerLevel.base + Layout.treeDisclosureWidth.base
            + Layout.spacingXSmall.base + Layout.mediumIconSize.base + Layout.rowInnerSpacing.base
        for name in try vietnameseNames() {
            let text = size(of: name, font: Self.large.body)
            #expect(fixed + text.width <= available, "\(name): \(fixed + text.width) > \(available)")
            #expect(text.height <= Self.large.treeRowHeight)
        }
    }

    /// A change row (badge, icon, name) with a Vietnamese name fits whole. On a submodule row the localized
    /// "Submodule" tag never truncates (fixed size): it and the badge, icon and gaps fit, and the name takes the rest
    /// (tail-truncated when it is longer, as at Medium).
    @Test func changeRowsFitAtTheNarrowestSidebar() async throws {
        let available = try await sidebarRowWidth()
        let fixed = Layout.statusBadgeSize.base + Layout.rowInnerSpacing.base + Layout.mediumIconSize.base + Layout
            .rowInnerSpacing.base
            + Layout.spacingXSmall.base
        for name in try vietnameseNames() {
            let text = size(of: name, font: Self.large.body)
            #expect(fixed + text.width <= available, "\(name): \(fixed + text.width) > \(available)")
            #expect(text.height <= Self.large.changeRowHeight)
        }
        let submodule = try vietnamese("git.change.submodule", table: "Workspace")
        let tag = size(of: submodule, font: UIScale.medium.font(Typography.badgeLetter)).width
        let nameRoom = available - fixed - Layout.rowInnerSpacing.base - tag
        #expect(nameRoom >= size(of: Self.minimumNameRoomSample, font: Self.large.body).width, "\(nameRoom)")
    }

    /// Find in Files rows: a result line's number column and a file header's name and count fit their rows.
    @Test func findRowsFitTheirHeights() {
        #expect(size(of: "1234", font: Self.large.lineNumber).width <= Layout.findLineNumberWidth.base)
        #expect(size(of: "Tệp mới", font: Self.large.secondary).height <= Self.large.findResultRowHeight)
        #expect(size(of: "Tệp mới", font: Self.large.body).height <= Self.large.findFileRowHeight)
    }

    /// Editor tab chips and terminal pills at every text size: the chip's fixed parts (padding, glyph, gaps, trailing
    /// control) leave room for a title inside the minimum width, a pill at its minimum width still shows "zsh" with
    /// its dot and close button, and both titles (preview italic too) fit the chip and pill heights.
    @Test(arguments: SidebarTextSize.allCases)
    func chipAndPillTitlesFit(_ textSize: SidebarTextSize) throws {
        let typography = SidebarTypography.tokens(for: textSize)
        let editorFixed = Layout.editorTabChipLeadingPadding.base + Layout.editorTabIconSize.base
            + 2 * Layout.editorTabChipInnerGap.base + Layout.editorTabTrailingControlSize.base + Layout
            .editorTabChipTrailingPadding.base
        #expect(editorFixed < Layout.editorTabMinWidth.base)
        let pillFixed = 2 * Layout.terminalPillHorizontalPadding.base + Layout.terminalPillDotSize.base
            + 2 * Layout.terminalPillInnerGap.base + Layout.editorTabTrailingControlSize.base
        let shell = size(of: "zsh", font: typography.pillTitle(selected: true)).width
        #expect(pillFixed + shell <= Layout.terminalTabMinWidth.base, "\(textSize)")
        let label = try vietnamese("nameSheet.newFile.title", table: "Workspace")
        for font in [
            typography.tabTitle(selected: true, isPreview: false),
            typography.tabTitle(selected: false, isPreview: true),
        ] {
            #expect(size(of: label, font: font).height <= Layout.editorTabChipHeight.base, "\(textSize)")
        }
        #expect(size(of: label, font: typography.pillTitle(selected: true)).height <= Layout.terminalPillHeight.base)
        #expect(Layout.editorTabTrailingControlSize.base <= Layout.terminalPillHeight.base)
    }

    /// The navigator (not scaled) keeps room for its Vietnamese labels, both glyphs and a two-digit badge at the
    /// narrowest sidebar, with the selected (semibold) weight on both labels.
    @Test func navigatorKeepsRoomForItsVietnameseLabels() throws {
        let files = try vietnamese("sidebar.tab.files", table: "Workspace")
        let changes = try vietnamese("sidebar.tab.changes", table: "Workspace")
        let font = UIScale.medium.font(Typography.navigatorLabel(selected: true))
        let labels = [files, changes].map { size(of: $0, font: font).width }.reduce(0, +)
        let badge = size(of: "99", font: UIScale.medium.font(Typography.countBadge)).width + 2 * Layout
            .countBadgeHorizontalPadding.base
        let chips = 2 * (2 * Layout.navigatorChipHorizontalPadding.base + Layout.navigatorGlyphSize.base
            + Layout.navigatorChipInnerGap.base) + Layout.navigatorChipInnerGap.base + Layout.navigatorChipSpacing.base
        let room = Layout.sidebarMinWidth - 2 * Layout.sidebarNavigatorInset.base
        #expect(labels + badge + chips <= room, "\(labels + badge + chips) > \(room)")
    }

    /// Medium is the original look: the same fonts and row heights as before the setting existed.
    @Test func mediumIsTheOriginalLook() {
        let medium = SidebarTypography.tokens(for: .medium)
        #expect(medium.body == Font.body)
        #expect(medium.secondary == Font.callout)
        #expect(medium.lineNumber == Font.system(size: 11, design: .monospaced))
        #expect(medium.treeRowHeight == 24)
        #expect(medium.changeRowHeight == 24)
        #expect(medium.findResultRowHeight == 22)
        #expect(medium.findFileRowHeight == 26)
        #expect(EnvironmentValues().sidebarTypography == medium)
    }

    /// Small < Medium < Large in every token.
    @Test func sizesGrowFromSmallToLarge() {
        let sets = SidebarTextSize.allCases.map { SidebarTypography.tokens(for: $0) }
        for (smaller, larger) in zip(sets, sets.dropFirst()) {
            #expect(smaller.bodyPointSize < larger.bodyPointSize)
            #expect(smaller.secondaryPointSize < larger.secondaryPointSize)
            #expect(smaller.treeRowHeight < larger.treeRowHeight)
            #expect(smaller.changeRowHeight < larger.changeRowHeight)
            #expect(smaller.findResultRowHeight < larger.findResultRowHeight)
            #expect(smaller.findFileRowHeight < larger.findFileRowHeight)
            #expect(smaller.tabTitlePointSize < larger.tabTitlePointSize)
            #expect(smaller.pillTitlePointSize < larger.pillTitlePointSize)
        }
    }
}
