import AppKit
import CoreKit
@testable import Kite
import SwiftUI
import Testing

/// Step 50 W5 in hosted strips (FR-TERM-80 … 82): the measured natural width covers the pill SwiftUI draws (no title
/// that fits is truncated, and little room is left over), inline pills are drawn at their fitted widths, the
/// overflowing strip shows only whole pills (the room after them at rest shows nothing), the agent chevron hides
/// while the pills scroll, and a title that keeps changing moves the next pill at most once per interval.
@MainActor
@Suite(.serialized)
struct TerminalPillFitHostedTests {
    /// Display titles of different lengths, English and Vietnamese.
    private static let titles = ["Kite", "Tests", "a", "release notes for the next version", "thư mục dự án", "✳ p1"]
    /// What the measure may add beyond the drawn pill: the slack plus a point of glyph rounding.
    private static let measureMargin = Layout.terminalPillWidthSlack + 2

    private func terminal(titles: [String]) async -> TerminalTabsViewModel {
        let fixture = TerminalTestFixture()
        fixture.sessionProvider.queued = titles.map { FakeTerminalSession(title: "zsh — \($0)") }
        await fixture.loader.load()
        let terminal = fixture.makeViewModel()
        await terminal.activate()
        await SnapshotSessions.openTabs(titles.count, in: terminal)
        return terminal
    }

    /// The width SwiftUI gives `tab`'s pill on its own (its ideal width).
    private func drawnWidth(
        _ tab: TerminalTab, selected: Bool, agent: TerminalAgentKind?, scale: UIScale
    ) -> CGFloat {
        let typography = SidebarTypography.tokens(for: AppSettings.sidebarTextSize.defaultValue, scale: scale)
        let view = PillProbe { namespace in
            TerminalTabButton(
                tab: tab, isSelected: selected, agent: agent, chipNamespace: namespace, onSelect: {}, onClose: {}
            )
            .fixedSize()
        }
        .environment(\.uiScale, scale)
        .environment(\.sidebarTypography, typography)
        .environment(\.palette, Palette(theme: .kiteSky))
        return NSHostingView(rootView: view).fittingSize.width
    }

    @Test(arguments: [UITextSize.small, .medium, .extraLarge])
    func theMeasureCoversTheDrawnPill(size: UITextSize) async throws {
        let scale = size.scale
        let terminal = await terminal(titles: Self.titles)
        defer { terminal.terminateAll() }
        // One tab with a bell mark and one that ended, so every mark is measured.
        (terminal.tabs[0].session as? FakeTerminalSession)?.simulateBell()
        (terminal.tabs[1].session as? FakeTerminalSession)?.simulateExit(.exited(0))
        try await Task.sleep(for: SnapshotRenderer.settleTime)
        let typography = SidebarTypography.tokens(for: AppSettings.sidebarTextSize.defaultValue, scale: scale)
        let measure = TerminalPillMeasure(scale: scale, titlePointSize: typography.pillTitlePointSize)
        for tab in terminal.tabs {
            for agent in [nil] + TerminalAgentKind.allCases.map(Optional.some) {
                let mark = TerminalPillMark.resolve(
                    hasExited: tab.hasExited, isRunning: tab.isRunning, agent: agent
                )
                let natural = measure.naturalWidth(of: tab, mark: mark)
                let selected = drawnWidth(tab, selected: true, agent: agent, scale: scale)
                let unselected = drawnWidth(tab, selected: false, agent: agent, scale: scale)
                let name = "\(size) \(tab.displayTitle) \(mark) bell \(tab.bell.isMarked)"
                #expect(natural >= selected, "\(name): measured \(natural) < drawn \(selected)")
                #expect(natural >= unselected, "\(name): measured \(natural) < drawn \(unselected)")
                #expect(natural - selected <= Self.measureMargin, "\(name): measured \(natural), drawn \(selected)")
            }
        }
    }

    /// Inline at 900 pt: each pill is drawn at its natural width within the floor and the maximum, 2 pt apart.
    @Test func inlinePillsAreDrawnAtTheirFittedWidths() async throws {
        let terminal = await terminal(titles: Self.titles)
        let width: CGFloat = 900
        let window = host(terminal, width: width)
        defer {
            terminal.terminateAll()
            window.close()
        }
        try await Task.sleep(for: SnapshotRenderer.settleTime)
        let model = TerminalStripModels.strip(width: width, tabs: terminal.tabs, scale: .medium)
        try #require(!model.tabsOverflow)
        let naturals = TerminalStripModels.naturalWidths(of: terminal.tabs, scale: .medium)
        let pills = pillFrames(in: window)
        try #require(pills.count == Self.titles.count)
        for (pill, natural) in zip(pills, naturals) {
            #expect(abs(pill.width - model.width(ofNatural: natural)) <= Layout.measureTolerance, "\(pill.width)")
        }
        #expect(pills[0].width < Layout.terminalTabMinWidth.base, "\"Kite\" is not padded to a slot")
        #expect(abs(pills[2].width - Layout.terminalTabInlineMinWidth.base) <= Layout.measureTolerance, "the floor")
        #expect(pills[3].width > Layout.terminalTabMinWidth.base, "a long title gets more than the overflow width")
        #expect(pills[3].width <= Layout.terminalTabMaxWidth.base)
        for (left, right) in zip(pills, pills.dropFirst()) {
            #expect(abs(right.minX - left.maxX - Layout.terminalPillSpacing.base) < 1)
        }
    }

    /// The minimum window's header with seven pills of mixed widths: the viewport is the model's, the first resting
    /// position shows its whole pills, and the room after them (where the next pill would be cut) draws nothing.
    @Test(.tags(.rendering), .runsRendering) func theOverflowingStripShowsOnlyWholePills() async throws {
        let titles = ["a", "build", "release notes for the next version", "b", "make test", "zsh", "server logs"]
        let terminal = await terminal(titles: titles)
        terminal.select(id: terminal.tabs[0].id)
        let width = TerminalTabStripOverflowTests.narrowHeader
        let window = host(terminal, width: width)
        defer {
            terminal.terminateAll()
            window.close()
        }
        try await Task.sleep(for: SnapshotRenderer.settleTime)
        let model = TerminalStripModels.strip(width: width, tabs: terminal.tabs, scale: .medium)
        try #require(model.tabsOverflow)
        let shown = model.shownWidth(firstIndex: 0)
        try #require(shown < model.viewportWidth - Layout.terminalPillSpacing.base, "a position with room after it")
        #expect(model.visibleRange(firstIndex: 0).count >= 2)
        let scroller = try #require(FirstClickProbe.view(of: NSScrollView.self, under: window.contentView))
        let viewport = scroller.convert(scroller.bounds, to: nil)
        #expect(abs(viewport.width - model.viewportWidth) < 1)
        let bitmap = try drawing(of: window)
        let blank = viewport.minX + shown + Layout.terminalPillSpacing.base ..< viewport.maxX
        #expect(try inkColumns(in: bitmap, x: blank).isEmpty, "a cut pill shows after the whole ones")
        #expect(try !inkColumns(in: bitmap, x: viewport.minX ..< viewport.minX + shown).isEmpty, "the pills draw")
    }

    /// The agent chevron hides while the pills scroll: the New AI Session control is then the sparkle alone (the
    /// sparkle
    /// comes first, so the chevron going never moves it).
    @Test func theChevronHidesWhileThePillsScroll() async {
        let terminal = await terminal(titles: ["a"])
        defer { terminal.terminateAll() }
        let scale = UIScale.medium
        let control = { (chevron: Bool) in
            NSHostingView(rootView: TerminalNewAISessionButton(viewModel: terminal, showsChevron: chevron).fixedSize())
                .fittingSize.width
        }
        #expect(control(true) == scale.length(Layout.iconButtonSize) + scale.length(Layout.terminalAgentChevronWidth))
        #expect(control(false) == scale.length(Layout.iconButtonSize))
    }

    /// A title that changes every 100 ms (a task title with a spinner): the next pill moves at most once per
    /// interval, never through in-between positions, and ends where the last title puts it.
    @Test func aChangingTitleMovesTheStripAtMostOncePerInterval() async throws {
        let terminal = await terminal(titles: ["Kite", "Tests"])
        let window = host(terminal, width: 900)
        defer {
            terminal.terminateAll()
            window.close()
        }
        try await Task.sleep(for: SnapshotRenderer.settleTime)
        let session = try #require(terminal.tabs[0].session as? FakeTerminalSession)
        let titles = ["✳ Fixing", "✶ Fixing the tests", "✻ Fix", "✽ Fixing the test suite", "✳ Fixing tests"]
        var seen: [(time: ContinuousClock.Instant, x: CGFloat)] = []
        let start = ContinuousClock.now
        let end = start + Timing.terminalPillWidthInterval + .milliseconds(800)
        var step = 0
        while ContinuousClock.now < end {
            if step < 12 {
                session.title = "zsh — \(titles[step % titles.count])"
            }
            step += 1
            try await Task.sleep(for: .milliseconds(100))
            let x = try #require(pillFrames(in: window).last).minX
            if seen.last?.x != x {
                seen.append((ContinuousClock.now, x))
            }
        }
        #expect(seen.count <= 3, "positions: \(seen.map(\.x))") // The first change, then the folded last one.
        if seen.count == 3 {
            #expect(seen[2].time - seen[1].time >= Timing.terminalPillWidthInterval - .milliseconds(150))
        }
        let naturals = TerminalStripModels.naturalWidths(of: terminal.tabs, scale: .medium)
        let model = TerminalStripModels.strip(width: 900, tabs: terminal.tabs, scale: .medium)
        let expected = Layout.terminalHeaderLeadingInset.base + model.width(ofNatural: naturals[0])
            + Layout.terminalPillSpacing.base
        #expect(abs((seen.last?.x ?? 0) - expected) <= Layout.measureTolerance, "the last title's width")
    }

    /// live0110 (LF.chat): Claude Code starts in a "zsh" tab: the probe puts the sparkle in place of the dot, then its
    /// title "✳ p1" arrives. Well inside the width interval the pill is as wide as that title with the sparkle needs,
    /// so the title is not cut to "✳…" (the mark change starts no interval, `TerminalPillWidthThrottle`).
    @Test func anAgentMarkThenItsTitleGetTheirWidthAtOnce() async throws {
        let terminal = await terminal(titles: ["Kite"])
        let window = host(terminal, width: 900)
        defer {
            terminal.terminateAll()
            window.close()
        }
        try await Task.sleep(for: SnapshotRenderer.settleTime)
        let tab = try #require(terminal.tabs.first)
        let session = try #require(tab.session as? FakeTerminalSession)
        session.title = "zsh — Kite x" // A title change first, as typing the command line does: an interval starts.
        try await Task.sleep(for: .milliseconds(200))
        terminal.claudeTabIDs = [tab.id]
        try await Task.sleep(for: .milliseconds(200))
        session.title = "✳ p1"
        try await Task.sleep(for: .milliseconds(500)) // Well inside `Timing.terminalPillWidthInterval`.
        let typography = SidebarTypography.tokens(for: AppSettings.sidebarTextSize.defaultValue, scale: .medium)
        let measure = TerminalPillMeasure(scale: .medium, titlePointSize: typography.pillTitlePointSize)
        let natural = measure.naturalWidth(of: tab, mark: .agent(.claude))
        let model = TerminalStripModels.strip(width: 900, tabs: terminal.tabs, scale: .medium)
        let pill = try #require(pillFrames(in: window).first)
        #expect(abs(pill.width - model.width(ofNatural: natural)) <= Layout.measureTolerance, "\(pill.width)")
    }

    private func host(_ terminal: TerminalTabsViewModel, width: CGFloat) -> NSWindow {
        let content = TerminalTabBarView(viewModel: terminal)
            .environment(\.locale, Locale(identifier: "en"))
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        return HostingWindowFactory.makeWindow(
            with: content, size: NSSize(width: width, height: Layout.terminalHeaderHeight.base)
        )
    }

    /// The pills' frames in window coordinates, leading first (each pill's hover probe, `HoverRecheckView`).
    private func pillFrames(in window: NSWindow) -> [NSRect] {
        FirstClickProbe.views(of: HoverRecheckView.self, under: window.contentView)
            .map { $0.convert($0.bounds, to: nil) }
            .sorted { $0.minX < $1.minX }
    }

    private func drawing(of window: NSWindow) throws -> NSBitmapImageRep {
        let view = try #require(window.contentView)
        let bitmap = try #require(view.bitmapImageRepForCachingDisplay(in: view.bounds))
        view.cacheDisplay(in: view.bounds, to: bitmap)
        return bitmap
    }

    /// The pixel columns within `x` (points) where any pixel differs from the header's background (its top row).
    private func inkColumns(in bitmap: NSBitmapImageRep, x: Range<CGFloat>) throws -> [Int] {
        let pixelsPerPoint = CGFloat(bitmap.pixelsWide) / bitmap.size.width
        let columns = Int((x.lowerBound * pixelsPerPoint).rounded(.up)) ..<
            Int((x.upperBound * pixelsPerPoint).rounded(.down))
        var inked: [Int] = []
        for column in columns {
            let background = try #require(bitmap.colorAt(x: column, y: 0)?.usingColorSpace(.sRGB))
            let differs = (0 ..< bitmap.pixelsHigh).contains { row in
                guard let pixel = bitmap.colorAt(x: column, y: row)?.usingColorSpace(.sRGB) else {
                    return false
                }
                return [
                    pixel.redComponent - background.redComponent, pixel.greenComponent - background.greenComponent,
                    pixel.blueComponent - background.blueComponent,
                ].contains { abs($0) > Self.inkThreshold }
            }
            if differs {
                inked.append(column)
            }
        }
        return inked
    }

    /// A channel difference from the background that counts as ink.
    private static let inkThreshold: CGFloat = 0.08
}

/// Gives a hosted pill the namespace its raised plate needs.
private struct PillProbe<Content: View>: View {
    @Namespace private var namespace
    @ViewBuilder let content: (Namespace.ID) -> Content

    var body: some View {
        content(namespace)
    }
}
