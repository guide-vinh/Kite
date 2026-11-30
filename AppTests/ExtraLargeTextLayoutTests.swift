import AppKit
@testable import Kite
import SwiftUI
import Testing

/// The Extra Large UI text size (brief 28 round C) does not clip at the smallest layout, with Vietnamese where it is
/// longer: a tree row (sidebar at `Layout.sidebarMinWidth`, which does not scale), editor tab chips and terminal pills,
/// a Search Everywhere result row in the Extra Large card, an expanded rail row, and the Settings rows (title and
/// control on one line inside the Extra Large Settings window, `ExtraLargeTextLayoutTests+Settings`). Modelled on
/// `SidebarLargeTextLayoutTests`: real fonts measured by SwiftUI, real views hosted where they can be.
@MainActor
struct ExtraLargeTextLayoutTests {
    static let scale = UITextSize.extraLarge.scale
    private static let typography = SidebarTypography.tokens(for: .medium, scale: scale)
    /// The tree depth of the checked rows (inside a top-level folder).
    private static let treeDepth: CGFloat = 1

    static func vietnamese(_ key: String, table: String) throws -> String {
        try LocalizationBundle.bundle(for: "vi").localizedString(forKey: key, value: nil, table: table)
    }

    /// The natural size of `text` drawn in `font` by SwiftUI.
    static func size(of text: String, font: Font) -> NSSize {
        NSHostingView(rootView: Text(verbatim: text).font(font).lineLimit(1).fixedSize()).fittingSize
    }

    /// The natural size of `view` hosted at Extra Large in Vietnamese.
    static func fittingSize(of view: some View) -> NSSize {
        NSHostingView(rootView: view
            .environment(\.uiScale, scale)
            .environment(\.locale, Locale(identifier: "vi"))
            .environment(\.palette, Palette(theme: .kiteSky))
            .fixedSize()).fittingSize
    }

    private func length(_ token: ScalableLength) -> CGFloat {
        Self.scale.length(token)
    }

    /// The width SwiftUI gives a row of a sidebar list at the narrowest sidebar, with Extra Large rows.
    private func sidebarRowWidth() async throws -> CGFloat {
        let probe = NSView()
        let list = List {
            Color.clear
                .frame(maxWidth: .infinity, minHeight: Self.typography.treeRowHeight)
                .background(FrameProbe(view: probe))
                .listRowInsets(Layout.sidebarRowInsets)
        }
        .listStyle(.sidebar)
        .environment(\.sidebarRowSize, .small)
        let size = NSSize(width: Layout.sidebarMinWidth, height: Self.scale.length(Layout.windowMinHeight))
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

    /// The Vietnamese New File / New Folder names at the first nesting level fit whole beside the Extra Large indent,
    /// chevron and icon, and every line fits the Extra Large row height.
    @Test func treeRowFitsAtTheNarrowestSidebar() async throws {
        let available = try await sidebarRowWidth()
        let fixed = Self.treeDepth * length(Layout.treeIndentPerLevel) + length(Layout.treeDisclosureWidth)
            + length(Layout.spacingXSmall) + length(Layout.mediumIconSize) + length(Layout.rowInnerSpacing)
        for key in ["nameSheet.newFile.title", "nameSheet.newFolder.title"] {
            let name = try Self.vietnamese(key, table: "Workspace")
            let text = Self.size(of: name, font: Self.typography.body)
            #expect(fixed + text.width <= available, "\(name): \(fixed + text.width) > \(available)")
            #expect(text.height <= Self.typography.treeRowHeight, "\(name)")
            #expect(text.height <= Self.typography.changeRowHeight, "\(name)")
        }
        #expect(Self.size(of: "Tệp mới", font: Self.typography.body).width > Self.size(of: "Tệp mới", font: .body)
            .width)
    }

    /// Editor tab chips and terminal pills at Extra Large, for every sidebar text size it composes with: the fixed
    /// parts leave room for a title inside the minimum chip width, a minimum-width pill still shows "zsh", and the
    /// Vietnamese title (preview italic too) fits the chip and pill heights.
    @Test(arguments: SidebarTextSize.allCases)
    func tabChipAndPillFit(_ sidebarSize: SidebarTextSize) throws {
        let typography = SidebarTypography.tokens(for: sidebarSize, scale: Self.scale)
        let chipFixed = length(Layout.editorTabChipLeadingPadding) + length(Layout.editorTabIconSize)
            + 2 * length(Layout.editorTabChipInnerGap) + length(Layout.editorTabTrailingControlSize)
            + length(Layout.editorTabChipTrailingPadding)
        let shortTitle = Self.size(of: "a.c", font: typography.tabTitle(selected: true, isPreview: false)).width
        #expect(chipFixed + shortTitle <= length(Layout.editorTabMinWidth), "\(sidebarSize)")
        let pillFixed = 2 * length(Layout.terminalPillHorizontalPadding) + length(Layout.terminalPillDotSize)
            + 2 * length(Layout.terminalPillInnerGap) + length(Layout.editorTabTrailingControlSize)
        let shell = Self.size(of: "zsh", font: typography.pillTitle(selected: true)).width
        #expect(pillFixed + shell <= length(Layout.terminalTabMinWidth), "\(sidebarSize)")
        let label = try Self.vietnamese("nameSheet.newFile.title", table: "Workspace")
        for font in [
            typography.tabTitle(selected: true, isPreview: false),
            typography.tabTitle(selected: false, isPreview: true),
        ] {
            #expect(Self.size(of: label, font: font).height <= length(Layout.editorTabChipHeight), "\(sidebarSize)")
        }
        let pill = Self.size(of: label, font: typography.pillTitle(selected: true)).height
        #expect(pill <= length(Layout.terminalPillHeight), "\(sidebarSize)")
        #expect(length(Layout.editorTabChipHeight) <= length(Layout.editorTabBandHeight))
    }

    /// The longest Vietnamese Settings result of Search Everywhere (title, tab, no shortcut) and an action row with a
    /// shortcut, hosted at their ideal width, fit the Extra Large card; their text fits the Extra Large row height.
    @Test func popupResultRowFitsTheCard() throws {
        let bundle = try LocalizationBundle.bundle(for: "vi")
        let locale = Locale(identifier: "vi")
        let longest = try #require(SettingsControl.allCases.max {
            $0.title(bundle: bundle, locale: locale).count < $1.title(bundle: bundle, locale: locale).count
        })
        let rows: [(title: String, detail: String, shortcut: String?)] = try [
            (longest.title(bundle: bundle, locale: locale), longest.tab.title(bundle: bundle, locale: locale), nil),
            // The menu title is the system's Vietnamese Edit menu (an action's detail is its menu).
            (Self.vietnamese("search.menu.findInFiles", table: "Search"), "Sửa", "⇧⌘F"),
        ]
        let card = length(Layout.quickOpenWidth)
        for (title, detail, shortcut) in rows {
            let row = SearchEverywhereRowView(
                symbol: SymbolName.settingsAppearance, title: title, highlights: [0 ..< 2], detail: detail,
                shortcut: shortcut, isEnabled: true, isSelected: true
            )
            let ideal = Self.fittingSize(of: row)
            #expect(ideal.width <= card, "\(title): \(ideal.width) > \(card)")
            #expect(ideal.height == length(Layout.quickOpenRowHeight))
            let text = Self.size(of: title, font: Self.scale.font(Typography.popupRowTitle)).height
            #expect(text <= length(Layout.quickOpenRowHeight))
        }
        #expect(card <= Self.scale.length(Layout.windowMinWidth), "the card fits the Extra Large minimum window")
    }

    /// An expanded rail row at Extra Large: with all three status glyphs on the name's line, a dirty project's
    /// Vietnamese second line ("main · 12 …") fits whole beside the avatar, and the name over the second line fits the
    /// row height.
    @Test func expandedRailRowFits() throws {
        let item = ProjectRailItem(
            url: URL(filePath: "/Developer/maple-web", directoryHint: .isDirectory),
            snapshot: ProjectRailSnapshot(branch: "main", changedFileCount: 12),
            terminal: ProjectTerminalStatus(isTerminalRunning: true, claude: .running)
        )
        let vietnamese = try LocalizationBundle.bundle(for: "vi")
        let detail = ProjectRailRowDetail.text(for: item, bundle: vietnamese, locale: Locale(identifier: "vi"))
        #expect(detail.hasPrefix("main"))
        let glyphs = Self.fittingSize(of: ProjectRailRowGlyphs(item: item)).width
        #expect(glyphs >= 2 * length(Layout.projectRailRowGlyphSize) + length(Layout.projectRailRowDirtyDotSize))
        // The glyphs share the name's line only (RAILPOLISH): the second line has the whole text width.
        let detailRoom = length(Layout.projectRailRowPlateWidth) - length(Layout.projectRailRowAvatarInset)
            - length(Layout.projectRailAvatarSize) - length(Layout.projectRailRowAvatarGap)
            - length(Layout.projectRailRowTrailingPadding)
        let room = detailRoom - length(Layout.projectRailRowGlyphsGap) - glyphs
        let detailSize = Self.size(of: detail, font: Self.scale.font(Typography.railRowDetail))
        #expect(detailSize.width <= detailRoom, "\(detail): \(detailSize.width) > \(detailRoom)")
        let name = Self.size(of: item.name, font: Self.scale.font(Typography.railRowNameCurrent))
        #expect(name.width <= room, "\(item.name): \(name.width) > \(room)")
        #expect(name.height + detailSize.height <= length(Layout.projectRailTileHeight))
        let row = ProjectRailRowContent(
            item: item,
            isCurrent: true,
            isHovered: false,
            isPressed: false,
            isFocused: false
        )
        let hosted = Self.fittingSize(of: row)
        #expect(hosted.width == length(Layout.projectRailExpandedWidth))
        #expect(hosted.height == length(Layout.projectRailTileHeight))
    }
}
