import AppKit
@testable import Kite
import os
import Testing

/// Step 28 round B: the window minimums, the main area's minimum height, the Find in Files card and the project rail
/// follow the UI text size, so every surface still fits at Extra Large (brief 28, Design 9 and "Round B additions").
@MainActor
struct TextSizeWindowGeometryTests {
    private static let extraLarge = UITextSize.extraLarge.scale
    /// Allowed difference between a pane's height and the expected one (pixel rounding).
    private static let tolerance: CGFloat = 1

    /// At Extra Large the tab band (52), the path bar (31) and two 42 pt banners need 19 pt more than at Medium, plus
    /// the unscaled gutters and hairlines (16): 183.
    @Test func mainAreaMinimumFollowsTheScale() {
        let scale = Self.extraLarge
        let bands = scale.length(Layout.editorTabBandHeight) + scale.length(Layout.breadcrumbHeight)
        let banners = scale.length(Layout.barMinHeight) + scale.length(Layout.barMinHeight)
        #expect(Layout.mainAreaMinHeight(at: scale) == Double(bands + banners) + Layout.mainAreaMinHeightChrome)
        #expect(Layout.mainAreaMinHeight(at: scale) == 183)
        let heights = UITextSize.allCases.map { Layout.mainAreaMinHeight(at: $0.scale) }
        #expect(heights == heights.sorted(), "grows with the size")
    }

    /// At the Extra Large minimum window height the split view keeps the Extra Large main area minimum; back at
    /// Medium the panel takes its stored height again within the Medium minimum.
    @Test func splitViewKeepsTheExtraLargeMainAreaMinimum() {
        let layout = WorkspaceLayoutViewModel(store: FakeSettingsStore(), saveDebounce: .zero)
        let coordinator = WorkspaceSplitCoordinator(layout: layout)
        coordinator.update(scale: Self.extraLarge)
        let splitView = coordinator.makeSplitView()
        let height = Self.extraLarge.length(Layout.windowMinHeight)
        let window = NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: Layout.windowDefaultWidth, height: height),
            styleMask: [.titled, .resizable], backing: .buffered, defer: true
        )
        window.isReleasedWhenClosed = false
        window.contentView = splitView
        defer { window.close() }
        window.layoutIfNeeded()
        splitView.layoutSubtreeIfNeeded()
        let main = splitView.bounds.height - splitView.dividerThickness - coordinator.bottomPane.frame.height
        #expect(main >= CGFloat(Layout.mainAreaMinHeight(at: Self.extraLarge)) - Self.tolerance, "main \(main)")
        #expect(coordinator.bottomPane.frame.height >= CGFloat(Layout.bottomPanelMinHeight))
        coordinator.update(scale: .medium)
        let mediumMain = splitView.bounds.height - splitView.dividerThickness - coordinator.bottomPane.frame.height
        #expect(mediumMain >= CGFloat(Layout.mainAreaMinHeight(at: .medium)) - Self.tolerance)
        #expect(coordinator.scale == .medium)
    }

    @Test func windowMinimumsFollowTheScale() {
        #expect(Self.extraLarge.length(Layout.windowMinWidth) == 936)
        #expect(Self.extraLarge.length(Layout.windowMinHeight) == 546)
        // The Extra Large main area minimum and the bottom panel minimum fit the Extra Large window minimum.
        let needed = Layout.mainAreaMinHeight(at: Self.extraLarge) + Layout.bottomPanelMinHeight
        #expect(Double(Self.extraLarge.length(Layout.windowMinHeight)) >= needed)
    }

    /// The rail's width and the window minimum it sets: 76 / 276 pt and 936 / 1136 pt at Extra Large, enough for the
    /// rail, the sidebar's and the main area's minimums.
    @Test func railAndWindowMinimumWidthFollowTheScale() {
        let rail = ProjectRailViewModel(
            source: FakeProjectRailSource([URL(filePath: "/projects/kite", directoryHint: .isDirectory)]),
            switcher: FakeProjectWindowSwitcher(), revealer: FakeFileRevealer(), pasteboard: FakePasteboardWriter(),
            opener: FakeProjectOpener(), settings: FakeSettingsStore(), announcer: FakeProjectRailAnnouncer(),
            logger: Logger(subsystem: "kite.tests", category: "TextSizeWindowGeometryTests")
        )
        #expect(rail.railWidth(at: Self.extraLarge) == 76) // RAILCENTER: the traffic lights' need, over 68.
        #expect(rail.windowMinWidth(at: Self.extraLarge) == 936)
        rail.setExpanded(true)
        #expect(rail.railWidth(at: Self.extraLarge) == 276)
        #expect(rail.columnWidth(at: Self.extraLarge) == 276)
        #expect(rail.windowMinWidth(at: Self.extraLarge) == 1136)
        let needed = rail.columnWidth(at: Self.extraLarge) + Layout.sidebarMinimumWidth(at: Self.extraLarge)
            + Layout.mainAreaMinWidth
        #expect(Double(rail.windowMinWidth(at: Self.extraLarge)) >= needed)
    }

    /// With the scaled sidebar minimum (brief 30 G1), at Large and Extra Large, rail collapsed and expanded, the
    /// sidebar and the main area's minimum fit the window minimum.
    @Test(arguments: [UITextSize.large, .extraLarge], [false, true])
    func scaledSidebarMinimumFitsTheWindowMinimum(size: UITextSize, expanded: Bool) {
        let rail = ProjectRailViewModel(
            source: FakeProjectRailSource([URL(filePath: "/projects/kite", directoryHint: .isDirectory)]),
            switcher: FakeProjectWindowSwitcher(), revealer: FakeFileRevealer(), pasteboard: FakePasteboardWriter(),
            opener: FakeProjectOpener(), settings: FakeSettingsStore(), announcer: FakeProjectRailAnnouncer(),
            logger: Logger(subsystem: "kite.tests", category: "TextSizeWindowGeometryTests")
        )
        rail.setExpanded(expanded)
        let scale = size.scale
        let needed = Double(rail.columnWidth(at: scale)) + Layout.sidebarMinimumWidth(at: scale) + Layout
            .mainAreaMinWidth
        #expect(Double(rail.windowMinWidth(at: scale)) >= needed, "\(size) expanded \(expanded)")
    }

    /// The Find in Files card is 1092 pt wide at Extra Large in a wide window, keeps the unscaled 80 pt margins in a
    /// narrow one, and its minimum height (484) still fits the Extra Large minimum window.
    @Test func findPopupFollowsTheScale() {
        let wide = FindPopupGeometry.cardSize(in: CGSize(width: 2000, height: 1200), scale: Self.extraLarge)
        #expect(wide.width == 1092)
        let narrow = FindPopupGeometry.cardSize(in: CGSize(width: 1000, height: 1200), scale: Self.extraLarge)
        #expect(narrow.width == 1000 - 2 * Layout.findPopupWindowMargin)
        let windowHeight = Self.extraLarge.length(Layout.windowMinHeight)
        let low = FindPopupGeometry.cardSize(in: CGSize(width: 2000, height: windowHeight), scale: Self.extraLarge)
        #expect(low.height == Self.extraLarge.length(Layout.findPopupMinHeight))
        #expect(low.height <= windowHeight - 2 * Layout.findPopupVerticalWindowMargin)
    }
}
