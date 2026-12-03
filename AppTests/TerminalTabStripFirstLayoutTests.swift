import AppKit
import CoreKit
@testable import Kite
import SwiftUI
import Testing

/// Brief 43 Peer 7: the overflowing terminal strip shows the selected pill on its **first** layout pass. It used to
/// start at the first pill and scroll to the selected one with a `scrollTo` from `onChange(initial:)`, which took
/// effect only if a later layout pass came (some `p-tabs-overflow-*` runs showed tabs 1–2 with tab 4 or 7 selected);
/// the overflow buttons read a scroll offset measured after layout, so they lagged too. Here the window is built and
/// laid out once (`HostingWindowFactory`) and read before any run-loop turn: the pills' scroll view rests where the
/// strip model says, with the selected pill whole inside it, and the drawn strip (pills, fades and the «N / »N
/// buttons) is already the one it settles to.
@MainActor
@Suite(.serialized)
struct TerminalTabStripFirstLayoutTests {
    struct Case: CustomTestStringConvertible, Sendable {
        let name: String
        /// The header's width (the window's).
        let width: CGFloat
        let count: Int

        var testDescription: String {
            name
        }
    }

    enum Position: String, CaseIterable, Sendable {
        case first, middle, last

        func index(count: Int) -> Int {
            switch self {
            case .first: 0
            case .middle: count / 2
            case .last: count - 1
            }
        }
    }

    /// The minimum window's terminal header at Medium (one button after the viewport: »N, «N), and a wide
    /// header with room for a button on each side.
    nonisolated static let cases = [
        Case(name: "minimum", width: TerminalTabStripOverflowTests.narrowHeader, count: 7),
        Case(name: "wide", width: 900, count: 14),
    ]

    @MainActor
    private struct Hosted {
        let terminal: TerminalTabsViewModel
        let window: NSWindow
        let scroller: NSScrollView

        func close() {
            terminal.terminateAll()
            window.close()
        }
    }

    /// The model of the hosted strip. Step 50 W5: the pills fit their titles ("tab 1" …, each with the running dot),
    /// so the model is built from those natural widths rather than from equal minimum-width pills.
    private func strip(_ test: Case) -> TerminalTabStripOverflow {
        let scale = UIScale.medium
        return TerminalStripModels.strip(
            available: test.width - 2 * scale.length(Layout.terminalHeaderLeadingInset),
            naturalWidths: TerminalStripModels.naturalWidths(
                titles: (1 ... test.count).map { "tab \($0)" },
                scale: scale
            ),
            scale: scale
        )
    }

    /// The strip with `selected` chosen before its window exists, built and laid out once (no run-loop turn).
    private func hosted(_ test: Case, selected: Int) async throws -> Hosted {
        let fixture = TerminalTestFixture()
        fixture.sessionProvider.queued = (1 ... test.count).map { FakeTerminalSession(title: "zsh — tab \($0)") }
        await fixture.loader.load()
        let terminal = fixture.makeViewModel()
        await terminal.activate()
        await SnapshotSessions.openTabs(test.count, in: terminal)
        terminal.select(id: terminal.tabs[selected].id)
        let content = TerminalTabBarView(viewModel: terminal)
            .environment(\.locale, Locale(identifier: "en"))
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        let window = HostingWindowFactory.makeWindow(
            with: content, size: NSSize(width: test.width, height: Layout.terminalHeaderHeight.base)
        )
        let scroller = try #require(Self.scrollView(in: window.contentView))
        return Hosted(terminal: terminal, window: window, scroller: scroller)
    }

    @Test(.tags(.rendering), .runsRendering, arguments: cases, Position.allCases)
    func theSelectedPillShowsOnTheFirstLayout(_ test: Case, position: Position) async throws {
        let model = strip(test)
        try #require(model.tabsOverflow)
        let selected = position.index(count: test.count)
        let hosted = try await hosted(test, selected: selected)
        defer { hosted.close() }
        // Read before anything awaits: the first layout pass only.
        let visible = hosted.scroller.contentView.bounds
        let firstDrawing = try Self.drawing(of: hosted.window)
        #expect(TerminalStripModels.naturalWidths(of: hosted.terminal.tabs, scale: .medium)
            == TerminalStripModels.naturalWidths(titles: (1 ... test.count).map { "tab \($0)" }, scale: .medium))
        let first = model.firstIndex(revealing: selected, from: 0)
        #expect(abs(visible.width - model.viewportWidth) < 1, "the viewport is whole pills")
        #expect(abs(visible.minX - model.offset(firstIndex: first)) < 1, "\(test.name) \(position): \(visible.minX)")
        let pillStart = model.pillStart(selected)
        let pillEnd = pillStart + model.pillWidth(selected)
        #expect(pillStart >= visible.minX - 1 && pillEnd <= visible.maxX + 1, "the selected pill is whole in view")
        #expect(model.showsOverflowButton(firstIndex: first))

        // Nothing moves afterwards: the first drawing (pills, fades, overflow buttons) is the settled one.
        try await Task.sleep(for: SnapshotRenderer.settleTime)
        #expect(hosted.scroller.contentView.bounds.minX == visible.minX)
        #expect(try Self.drawing(of: hosted.window) == firstDrawing, "\(test.name) \(position)")
    }

    /// After the first layout, a selection still scrolls the strip to show the newly selected pill, and the strip then
    /// draws exactly as one first shown with that pill selected (the same position, fades and overflow buttons).
    @Test(.tags(.rendering), .runsRendering, arguments: cases)
    func aLaterSelectionStillScrollsToThePill(_ test: Case) async throws {
        let model = strip(test)
        let hosted = try await hosted(test, selected: 0)
        defer { hosted.close() }
        #expect(hosted.scroller.contentView.bounds.minX == 0)
        let last = test.count - 1
        hosted.terminal.select(id: hosted.terminal.tabs[last].id)
        let expected = model.offset(firstIndex: model.firstIndex(revealing: last, from: 0))
        #expect(expected > 0)
        let reached = await Poll.until { abs(hosted.scroller.contentView.bounds.minX - expected) < 1 }
        #expect(reached, "\(test.name): rests at \(hosted.scroller.contentView.bounds.minX), expected \(expected)")
        try await Task.sleep(for: SnapshotRenderer.settleTime) // The selection plate's move ends.
        let shownLast = try await self.hosted(test, selected: last)
        defer { shownLast.close() }
        #expect(try Self.drawing(of: hosted.window) == Self.drawing(of: shownLast.window))

        hosted.terminal.select(id: hosted.terminal.tabs[0].id)
        let back = await Poll.until { hosted.scroller.contentView.bounds.minX < 1 }
        #expect(back, "rests at \(hosted.scroller.contentView.bounds.minX)")
    }

    /// Brief 43 Peer 11: a later selection's scroll is not an animation, which advances only with display frames (none
    /// come while the display sleeps, and the clean gate saw the strip stay at 0). Every offset seen on the way is the
    /// old or the new resting one, also when the selection is made inside an animation (the overflow menu, a key).
    @Test(arguments: cases, [false, true])
    func aLaterSelectionLandsWithoutFrames(_ test: Case, insideAnimation: Bool) async throws {
        let model = strip(test)
        let hosted = try await hosted(test, selected: 0)
        defer { hosted.close() }
        let last = test.count - 1
        let expected = model.offset(firstIndex: model.firstIndex(revealing: last, from: 0))
        var seen: Set<CGFloat> = [hosted.scroller.contentView.bounds.minX]
        if insideAnimation {
            withAnimation(Motion.chipMove(reduceMotion: false)) {
                hosted.terminal.select(id: hosted.terminal.tabs[last].id)
            }
        } else {
            hosted.terminal.select(id: hosted.terminal.tabs[last].id)
        }
        let reached = await Poll.until {
            seen.insert(hosted.scroller.contentView.bounds.minX)
            return abs(hosted.scroller.contentView.bounds.minX - expected) < 1
        }
        #expect(reached, "\(test.name): rests at \(hosted.scroller.contentView.bounds.minX), expected \(expected)")
        #expect(seen == [0, expected], "\(test.name): offsets seen \(seen.sorted())")
    }

    /// The position shown before any scroll comes from the selection; once scrolled, from the scroll (in range).
    @Test(arguments: cases)
    func theShownPositionAndItsAnchor(_ test: Case) {
        let model = strip(test)
        for selected in 0 ..< test.count {
            let shown = model.shownFirstIndex(scrolled: nil, selected: selected)
            #expect(shown == model.firstIndex(revealing: selected, from: 0))
            #expect(model.visibleRange(firstIndex: shown).contains(selected))
        }
        #expect(model.shownFirstIndex(scrolled: nil, selected: nil) == 0)
        #expect(model.shownFirstIndex(scrolled: 2, selected: test.count - 1) == 2)
        #expect(model.shownFirstIndex(scrolled: test.count + 5, selected: 0) == model.maximumFirstIndex)
        let anchors = (0 ... model.maximumFirstIndex).map { model.anchorX(firstIndex: $0) }
        #expect(anchors.first == 0)
        #expect(anchors.last == 1)
        #expect(zip(anchors, anchors.dropFirst()).allSatisfy { $0 < $1 })
    }

    /// The window's content as PNG data, drawn now (`cacheDisplay`; no run-loop turn).
    private static func drawing(of window: NSWindow) throws -> Data {
        let view = try #require(window.contentView)
        let bitmap = try #require(view.bitmapImageRepForCachingDisplay(in: view.bounds))
        view.cacheDisplay(in: view.bounds, to: bitmap)
        return try #require(bitmap.representation(using: .png, properties: [:]))
    }

    private static func scrollView(in view: NSView?) -> NSScrollView? {
        guard let view else {
            return nil
        }
        if let scroller = view as? NSScrollView {
            return scroller
        }
        return view.subviews.lazy.compactMap { scrollView(in: $0) }.first
    }
}
