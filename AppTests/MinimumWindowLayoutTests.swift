import AppKit
import CoreKit
@testable import Kite
import Testing

/// At the minimum window (`Layout.windowMinWidth` × `Layout.windowMinHeight`), at every sidebar text size and with the
/// bottom panel at its default and at a tall stored height, the main column's top row (the editor tab strip)
/// and the banners under it stay fully inside the window: the file content area under them is what gives way
/// (brief 24, round A1). Each case shows the error banner and a tab banner under it: the binary-file notice over Get
/// Info, the read-only notice over the editor, or the "changed on disk" banner over the editor.
///
/// The tab strip and the error banner's message are AppKit views (frames read directly). The notices are plain
/// SwiftUI, so the banners are found in the rendered pixels of the main column: under the tab strip the path bar, then
/// a run of rows at least a bar high (the error banner, then its hairline), then another (the tab banner).
@MainActor
@Suite(.tags(.rendering), .runsRendering)
struct MinimumWindowLayoutTests {
    enum TabBanner: CaseIterable {
        case binaryNotice
        case readOnlyNotice
        case changedOnDisk
    }

    /// Allowed difference between a frame edge and the window edge, and lost height of a run (pixel rounding).
    private static let tolerance: CGFloat = 1
    /// The visible height a bar needs: `Layout.barMinHeight` less its bottom hairline and the rounding.
    private static let barHeight = Layout.barMinHeight.base - Layout.hairlineWidth - tolerance
    /// The visible height of the path bar under the tab band (Floating Glass): its height less its hairline.
    private static let pathBarHeight = Layout.breadcrumbHeight.base - Layout.hairlineWidth - tolerance
    /// The stored bottom panel heights checked: none stored (the default) and a tall one (no fixed maximum since
    /// brief 42 B: 1200 pt is far taller than the minimum window).
    private nonisolated static let panelHeights: [Double?] = [nil, 1200]
    /// The watcher failure as the app reports it (FR-TREE-10: `~` path, Retry button).
    private static let error = SnapshotProject.watchFailure
    /// The leading part of the main column whose rows are sampled: the banners' icon and message, not their trailing
    /// buttons. At the minimum width the "changed on disk" banner's Reload and Keep Mine fills cover as many samples of
    /// a full-width row as its background (an exact tie, so the run split at random; Floating Glass fix round 1).
    private static let sampledWidthFraction: CGFloat = 0.5

    @Test(arguments: SidebarTextSize.allCases, panelHeights)
    func tabStripAndBannersStayInsideTheWindow(textSize: SidebarTextSize, panelHeight: Double?) async throws {
        for banner in TabBanner.allCases {
            let harness = try await MinimumWindowHarness.make(textSize: textSize, bottomPanelHeight: panelHeight)
            let context = "\(textSize), panel \(panelHeight.map { "\($0)" } ?? "default"), \(banner)"
            try await check(banner, in: harness, context: context)
            await harness.close()
        }
    }

    /// The same checks with tool windows hidden (round B): the sidebar, the terminal, or both.
    @Test(arguments: [(false, true), (true, false), (false, false)])
    func tabStripAndBannersStayInsideTheWindowWithToolWindowsHidden(sidebarVisible: Bool, terminalVisible: Bool)
        async throws
    {
        for banner in TabBanner.allCases {
            let harness = try await MinimumWindowHarness.make(
                textSize: .medium, bottomPanelHeight: nil,
                sidebarVisible: sidebarVisible, terminalVisible: terminalVisible
            )
            #expect(harness.workspace.toolWindows.isSidebarVisible == sidebarVisible)
            #expect(harness.workspace.toolWindows.isTerminalVisible == terminalVisible)
            let context = "sidebar \(sidebarVisible), terminal \(terminalVisible), \(banner)"
            try await check(banner, in: harness, context: context)
            await harness.close()
        }
    }

    /// The same checks with the rail expanded at its own minimum window (880 pt, rail extras), with every tool window
    /// shown, the sidebar hidden, and every tool window hidden.
    @Test(arguments: [(true, true), (false, true), (false, false)])
    func tabStripAndBannersStayInsideTheExpandedRailMinimumWindow(sidebarVisible: Bool, terminalVisible: Bool)
        async throws
    {
        for banner in TabBanner.allCases {
            let harness = try await MinimumWindowHarness.make(
                textSize: .medium, bottomPanelHeight: nil,
                sidebarVisible: sidebarVisible, terminalVisible: terminalVisible, railExpanded: true
            )
            #expect(harness.rail.rail.isExpanded)
            let context = "expanded rail, sidebar \(sidebarVisible), terminal \(terminalVisible), \(banner)"
            try await check(banner, in: harness, context: context)
            await harness.close()
        }
    }

    private func check(_ banner: TabBanner, in harness: MinimumWindowHarness, context: String) async throws {
        try await show(banner, in: harness)
        harness.workspace.errors.report(Self.error)
        let message = Self.error.bannerText() // As the banner draws it (path glued, brief 43 Peer 5 item 1).
        let window = harness.window
        let shown = await Poll.until {
            window.layoutIfNeeded()
            return harness.tabStripFrame() != nil && harness.selectableTextFrame(message) != nil
        }
        #expect(shown, "\(context): no tab strip or error banner")
        let bounds = harness.contentBounds
        let strip = try #require(harness.tabStripFrame(), "\(context): no tab strip")
        let errorText = try #require(harness.selectableTextFrame(message), "\(context): no error banner")
        #expect(isInside(strip, bounds), "\(context): tab strip \(strip) outside \(bounds)")
        #expect(isInside(errorText, bounds), "\(context): error message \(errorText) outside \(bounds)")

        let stripBottom = bounds.maxY - strip.minY // From the window's top edge.
        // Of the column, not of the strip: the strip ends before the top row's buttons (TERMHIDE: in the narrower part
        // one pixel row of the error message's text covered more samples than the banner and split its run).
        let sampled = strip.minX ... strip.minX + (bounds.maxX - strip.minX) * Self.sampledWidthFraction
        let runs = harness.rowRuns(columnX: sampled, from: stripBottom)
            .filter { $0.height > Layout.hairlineWidth + Self.tolerance } // Not the hairlines and rounding rows.
        #expect(runs.count >= 3, "\(context): runs under the tab strip \(runs)")
        guard runs.count >= 3 else { return }
        // First the path bar (breadcrumb), then the error banner, then the tab banner.
        #expect(abs(runs[0].top - stripBottom) <= Self.tolerance, "\(context): \(runs[0]) not under the strip")
        #expect(runs[0].height >= Self.pathBarHeight, "\(context): path bar rows \(runs[0])")
        #expect(runs[1].height >= Self.barHeight, "\(context): error banner rows \(runs[1])")
        #expect(runs[2].height >= Self.barHeight, "\(context): tab banner rows \(runs[2]) of \(runs)")
        #expect(runs[2].top + runs[2].height <= bounds.height, "\(context): tab banner rows \(runs[2]) of \(runs)")
    }

    private func isInside(_ frame: NSRect, _ bounds: NSRect) -> Bool {
        !frame.isEmpty
            && frame.minX >= bounds.minX - Self.tolerance && frame.maxX <= bounds.maxX + Self.tolerance
            && frame.minY >= bounds.minY - Self.tolerance && frame.maxY <= bounds.maxY + Self.tolerance
    }

    /// Opens the tab that shows `banner`.
    private func show(_ banner: TabBanner, in harness: MinimumWindowHarness) async throws {
        let workspace = harness.workspace
        switch banner {
        case .binaryNotice:
            await workspace.select(SnapshotProject.binaryFile).value // Binary in the fixture: the notice over Get Info.
            #expect(workspace.editorTabs.activeTab?.editor.notice != nil)
        case .readOnlyNotice, .changedOnDisk:
            let file = MinimumWindowHarness.swiftFile
            harness.project.fixture.textFiles.setText(
                EditorSnapshotSample.swiftSource, at: file, fingerprint: FakeTextFileService.fingerprint(1),
                readOnlyReason: banner == .readOnlyNotice ? .tooLargeToEdit : nil
            )
            await workspace.select(file).value
            let editor = try #require(workspace.editorTabs.activeEditor)
            if banner == .readOnlyNotice {
                #expect(editor.document?.headerNotice != nil)
            } else {
                editor.document?.pendingExternalChange = FakeTextFileService.fingerprint(2)
            }
        }
    }
}
