import AppKit
@testable import Kite
import SwiftUI
import Testing

/// The Large sidebar text size still fits the smallest layout (`Layout.windowMinWidth` × `windowMinHeight`, sidebar at
/// `Layout.sidebarMinWidth`) in Vietnamese: the measured width of each label in the Large font, plus the fixed parts
/// of its row (indent, chevron, icon, gaps, badge), is at most the width a sidebar list row really gets; every Large
/// line fits its row height; the segmented control (not scaled) keeps room for its labels; tab labels fit a tab at
/// its minimum width. The Medium set is today's look exactly.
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
        let size = NSSize(width: Layout.sidebarMinWidth, height: Layout.windowMinHeight)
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
        let fixed = CGFloat(Self.treeDepth) * Layout.treeIndentPerLevel + Layout.treeDisclosureWidth
            + Layout.spacingXSmall + Layout.mediumIconSize + Layout.rowInnerSpacing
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
        let fixed = Layout.statusBadgeSize + Layout.rowInnerSpacing + Layout.mediumIconSize + Layout.rowInnerSpacing
            + Layout.spacingXSmall
        for name in try vietnameseNames() {
            let text = size(of: name, font: Self.large.body)
            #expect(fixed + text.width <= available, "\(name): \(fixed + text.width) > \(available)")
            #expect(text.height <= Self.large.changeRowHeight)
        }
        let submodule = try vietnamese("git.change.submodule", table: "Workspace")
        let tag = size(of: submodule, font: Typography.badgeLetter).width
        let nameRoom = available - fixed - Layout.rowInnerSpacing - tag
        #expect(nameRoom >= size(of: Self.minimumNameRoomSample, font: Self.large.body).width, "\(nameRoom)")
    }

    /// Find in Files rows: a result line's number column and a file header's name and count fit their rows.
    @Test func findRowsFitTheirHeights() {
        #expect(size(of: "1234", font: Self.large.lineNumber).width <= Layout.findLineNumberWidth)
        #expect(size(of: "Tệp mới", font: Self.large.secondary).height <= Self.large.findResultRowHeight)
        #expect(size(of: "Tệp mới", font: Self.large.body).height <= Self.large.findFileRowHeight)
    }

    /// Editor and terminal tab labels at Large in a tab at its minimum width: the label plus padding and the trailing
    /// control (close button or unsaved dot; the terminal's running dot too) fit.
    @Test func tabLabelsFitATabAtItsMinimumWidth() throws {
        let editorLabel = try vietnamese("nameSheet.newFile.title", table: "Workspace")
        let editorFixed = 2 * Layout.editorTabHorizontalPadding + Layout.spacingMedium
            + Layout.editorTabTrailingControlSize
        #expect(editorFixed + size(of: editorLabel, font: Self.large.previewTabTitle).width <= Layout.editorTabMinWidth)
        let terminalFixed = 2 * Layout.terminalTabHorizontalPadding + Layout.terminalRunningDotSize
            + 2 * Layout.spacingMedium + Layout.editorTabTrailingControlSize
        let shellName = "zsh"
        #expect(terminalFixed + size(of: shellName, font: Self.large.secondary).width <= Layout.terminalTabMinWidth)
        #expect(size(of: editorLabel, font: Self.large.secondary).height <= Layout.terminalTabBarHeight)
    }

    /// Since step 21 the editor tabs sit in the window's traffic-light row (`EditorTabBarView`, height
    /// `TitlebarGeometry.rowHeight`, `Layout.titlebarRowHeight` until the window reports its own): at every sidebar
    /// size a permanent and a preview tab's label, and the trailing control, with the active tab's indicator line
    /// below them, fit that row's height.
    @Test(arguments: SidebarTextSize.allCases)
    func editorTabLabelsFitTheTitleRow(_ textSize: SidebarTextSize) throws {
        let typography = SidebarTypography.tokens(for: textSize)
        let label = try vietnamese("nameSheet.newFile.title", table: "Workspace")
        let room = Layout.titlebarRowHeight - Layout.terminalTabIndicatorHeight
        for font in [typography.secondary, typography.previewTabTitle] {
            let height = size(of: label, font: font).height
            #expect(height <= room, "\(textSize): \(height) > \(room)")
        }
        #expect(Layout.editorTabTrailingControlSize <= room)
    }

    /// The Files / Changes / Search control is not scaled: with Large in the environment its Vietnamese labels keep
    /// their room at the narrowest sidebar.
    @Test func segmentedControlKeepsRoomForItsVietnameseLabels() throws {
        let files = try vietnamese("sidebar.tab.files", table: "Workspace")
        let changes = try String(format: vietnamese("sidebar.tab.changes.count", table: "Workspace"), "99")
        let picker = SidebarTabPicker(selection: .constant(.files), filesTitle: files, changesTitle: changes)
            .environment(\.sidebarTypography, Self.large)
        let window = HostingWindowFactory.makeWindow(
            with: picker, size: NSSize(width: Layout.sidebarMinWidth, height: Layout.barMinHeight * 2)
        )
        defer { window.close() }
        window.layoutIfNeeded()
        let content = try #require(window.contentView)
        let control = try #require(Self.segmentedControl(in: content))
        let font = try #require(control.font)
        let labels = [files, changes].map { ($0 as NSString).size(withAttributes: [.font: font]).width }
        let segments = (0 ..< 2).map { control.width(forSegment: $0) }
        let room = control.frame.width - Layout.sidebarSearchSegmentWidth
        #expect(labels.reduce(0, +) + 2 * Layout.spacingMedium <= room, "\(labels) in \(room), segments \(segments)")
    }

    /// Medium is the original look: the same fonts and row heights as before the setting existed.
    @Test func mediumIsTheOriginalLook() {
        let medium = SidebarTypography.tokens(for: .medium)
        #expect(medium.body == Font.body)
        #expect(medium.secondary == Font.callout)
        #expect(medium.previewTabTitle == Font.callout.italic())
        #expect(medium.lineNumber == Font.system(size: 11, design: .monospaced))
        #expect(medium.treeRowHeight == 24)
        #expect(medium.changeRowHeight == 28)
        #expect(medium.findResultRowHeight == 22)
        #expect(medium.findFileRowHeight == 26)
        #expect(EnvironmentValues().sidebarTypography == medium)
    }

    /// Small < Medium < Large in every token.
    @Test func sizesGrowFromSmallToLarge() {
        let sets = SidebarTextSize.allCases.map(SidebarTypography.tokens(for:))
        for (smaller, larger) in zip(sets, sets.dropFirst()) {
            #expect(smaller.bodyPointSize < larger.bodyPointSize)
            #expect(smaller.secondaryPointSize < larger.secondaryPointSize)
            #expect(smaller.treeRowHeight < larger.treeRowHeight)
            #expect(smaller.changeRowHeight < larger.changeRowHeight)
            #expect(smaller.findResultRowHeight < larger.findResultRowHeight)
            #expect(smaller.findFileRowHeight < larger.findFileRowHeight)
        }
    }

    private static func segmentedControl(in view: NSView) -> NSSegmentedControl? {
        if let control = view as? NSSegmentedControl {
            return control
        }
        for subview in view.subviews {
            if let control = segmentedControl(in: subview) {
                return control
            }
        }
        return nil
    }
}
