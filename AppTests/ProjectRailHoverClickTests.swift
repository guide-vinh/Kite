import AppKit
import CoreKit
import Foundation
@testable import Kite
import os
import SwiftUI
import Testing

/// Real pointer events on a hosted rail (report R1): resting on a tile shows its hint after the delay; one click on
/// that tile or another switches on that first click, at once, and hides the hint; the hint never takes the pointer,
/// the keyboard or a tile's area; leaving the tile hides it at once; moving across the tiles shows none. Clicks go
/// through `NSApp.sendEvent`, the path AppKit's own event monitors see; hover goes to the hosting view (synthetic
/// moves do not drive its tracking areas).
@MainActor
@Suite(.serialized)
struct ProjectRailHoverClickTests {
    private static let urls = ["kite", "maple-web", "SwiftTerm"].map {
        URL(filePath: "/projects/\($0)", directoryHint: .isDirectory)
    }

    private static let windowSize = NSSize(width: 500, height: 400)
    /// "At once": the next frame or two, not a delay (an exit hides the hint in about 13 ms here).
    private static let atOnce: Duration = .milliseconds(100)
    /// A point in the window away from the rail.
    private static let away = NSPoint(x: windowSize.width - 1, y: 1)

    private let switcher = FakeProjectWindowSwitcher()
    private let scale = EnvironmentValues().uiScale
    private let viewModel: ProjectRailViewModel

    init() {
        viewModel = ProjectRailViewModel(
            source: FakeProjectRailSource(Self.urls), switcher: switcher, revealer: FakeFileRevealer(),
            pasteboard: FakePasteboardWriter(), opener: FakeProjectOpener(), settings: FakeSettingsStore(),
            announcer: FakeProjectRailAnnouncer(),
            logger: Logger(subsystem: "kite.tests", category: "ProjectRailHoverClickTests"),
            sleep: { try await FakeSleeper().sleep($0) } // Holds the badge poll; the tests do not need it.
        )
    }

    private func makeWindow() async throws -> NSWindow {
        let content = HStack(spacing: 0) {
            ProjectRailView(viewModel: viewModel, current: Self.urls[0], errors: nil)
                .frame(width: viewModel.railWidth(at: scale))
            Spacer(minLength: 0)
        }
        let window = HostingWindowFactory.makeWindow(with: content, size: Self.windowSize)
        window.orderFront(nil)
        try await Task.sleep(for: SnapshotRenderer.settleTime)
        // The pointer enters the window once, away from the rail; later moves are moves (a second "entered" while
        // inside would keep the tiles' hover from ever ending).
        try window.contentView?.mouseEntered(with: mouseEvent(.mouseMoved, at: Self.away, in: window))
        return window
    }

    /// Tile `index` in window coordinates (the rail's own layout constants).
    private func tileFrame(_ index: Int, in window: NSWindow) throws -> NSRect {
        let rows = ProjectRailDropTarget.rowFrames(
            count: Self.urls.count, top: scale.length(Layout.projectRailTopPadding),
            rowHeight: Layout.projectRailTileScale(at: scale).length(Layout.projectRailTileHeight),
            gap: Layout.projectRailTileScale(at: scale).length(Layout.projectRailTileGap)
        )
        let height = try #require(window.contentView?.bounds.height)
        // The coordinator tile (step 52) sits above the projects.
        let row = rows[index].offsetBy(dx: 0, dy: ProjectRailCoordinatorTile.height(at: scale, isExpanded: false))
        return NSRect(x: 0, y: height - row.maxY, width: viewModel.railWidth(at: scale), height: row.height)
    }

    private func centre(_ index: Int, in window: NSWindow) throws -> NSPoint {
        let frame = try tileFrame(index, in: window)
        return NSPoint(x: frame.midX, y: frame.midY)
    }

    private func mouseEvent(_ type: NSEvent.EventType, at point: NSPoint, in window: NSWindow) throws -> NSEvent {
        try #require(NSEvent.mouseEvent(
            with: type, location: point, modifierFlags: [], timestamp: ProcessInfo.processInfo.systemUptime,
            windowNumber: window.windowNumber, context: nil, eventNumber: 0,
            clickCount: type == .mouseMoved ? 0 : 1, pressure: type == .leftMouseDown ? 1 : 0
        ))
    }

    /// Moves the pointer to `point` (the hosting view's tracking-area handler, as AppKit calls it).
    private func move(to point: NSPoint, in window: NSWindow) throws {
        try #require(window.contentView).mouseMoved(with: mouseEvent(.mouseMoved, at: point, in: window))
    }

    private func hover(_ index: Int, in window: NSWindow) throws {
        try move(to: centre(index, in: window), in: window)
    }

    /// One click on tile `index`; returns the time from mouse-down to the switch, `nil` if it did not switch.
    private func click(_ index: Int, in window: NSWindow) async throws -> Duration? {
        let point = try centre(index, in: window)
        let before = switcher.switches.count
        let start = ContinuousClock.now
        try NSApp.sendEvent(mouseEvent(.leftMouseDown, at: point, in: window))
        try NSApp.sendEvent(mouseEvent(.leftMouseUp, at: point, in: window))
        await Task.yield() // One run-loop turn.
        return switcher.switches.count > before ? switcher.switchTimes[before] - start : nil
    }

    /// The visible hints of `window`'s own tiles: the hint is a child window of the tile's window. Not every window of
    /// the app: a hint of another test's window (one left open by a failed test, or a suite running in parallel) is
    /// not this test's, and counting it failed "leaving the tile hid its hint" now and then (FLAKY1).
    private func hintWindows(of window: NSWindow) -> [NSWindow] {
        (window.childWindows ?? []).filter { child in
            child.isVisible && (child.identifier == ProjectRailHintPresenter.panelIdentifier
                || child.className.localizedCaseInsensitiveContains("popover")) // Also an `NSPopover` hint.
        }
    }

    private func waitForHint(of window: NSWindow) async -> NSWindow? {
        _ = await Poll.until(timeout: .seconds(3)) { !hintWindows(of: window).isEmpty }
        return hintWindows(of: window).first
    }

    /// The hint takes no pointer or keyboard and covers no tile: it sits after the rail, top-aligned with the tile.
    private func expectPassive(_ hint: NSWindow, beside index: Int, in window: NSWindow) throws {
        #expect(hint.ignoresMouseEvents)
        #expect(!hint.canBecomeKey && !hint.canBecomeMain)
        #expect(!hint.isKeyWindow)
        let tiles = try (0 ..< Self.urls.count).map { try window.convertToScreen(tileFrame($0, in: window)) }
        #expect(tiles.allSatisfy { !$0.intersects(hint.frame) }, "the hint covers no tile")
        let tile = tiles[index]
        #expect(hint.frame.minX == tile.maxX + scale.length(Layout.projectRailHintGap))
        #expect(hint.frame.maxY == tile.maxY)
    }

    @Test(.tags(.timingBudget), .runsTimingBudget) func oneClickOnAnotherTileSwitchesWhileTheHintShows() async throws {
        let window = try await makeWindow()
        defer { window.close() } // Also when a requirement fails: an open window kept its hint timers running.
        try hover(1, in: window)
        let hint = try #require(await waitForHint(of: window), "resting on a tile shows its hint")
        try expectPassive(hint, beside: 1, in: window)
        try hover(2, in: window)
        #expect(
            await Poll.until(timeout: Self.atOnce) { hintWindows(of: window).isEmpty },
            "leaving tile 1 hid its hint"
        )
        let elapsed = try #require(await click(2, in: window), "the first click switches")
        #expect(switcher.switches == [.init(target: Self.urls[2], source: Self.urls[0])])
        #expect(elapsed < .milliseconds(100))
        #expect(hintWindows(of: window).isEmpty, "the press hid the hint")
    }

    @Test(.tags(.timingBudget), .runsTimingBudget)
    func oneClickOnTheHoveredTileSwitchesAndTheHintStaysHidden() async throws {
        let window = try await makeWindow()
        defer { window.close() } // Also when a requirement fails: an open window kept its hint timers running.
        try hover(1, in: window)
        let hint = try #require(await waitForHint(of: window))
        try expectPassive(hint, beside: 1, in: window)
        let elapsed = try #require(await click(1, in: window), "the first click switches")
        #expect(switcher.switches == [.init(target: Self.urls[1], source: Self.urls[0])])
        #expect(elapsed < .milliseconds(100))
        #expect(hintWindows(of: window).isEmpty)
        try await Task.sleep(for: Timing.projectRailPopoverDelay * 2)
        #expect(hintWindows(of: window).isEmpty, "no hint again until the pointer leaves the tile")
    }

    @Test(.tags(.timingBudget), .runsTimingBudget) func leavingTheTileHidesTheHintAtOnce() async throws {
        let window = try await makeWindow()
        defer { window.close() } // Also when a requirement fails: an open window kept its hint timers running.
        try hover(1, in: window)
        _ = try #require(await waitForHint(of: window))
        try move(to: Self.away, in: window)
        #expect(await Poll.until(timeout: Self.atOnce) { hintWindows(of: window).isEmpty })
    }

    @Test(.tags(.timingBudget), .runsTimingBudget) func movingAcrossTheTilesShowsNoHint() async throws {
        let window = try await makeWindow()
        defer { window.close() } // Also when a requirement fails: an open window kept its hint timers running.
        var shown = false
        for index in [0, 1, 2, 1, 0, 1, 2] {
            try hover(index, in: window)
            shown = await Poll
                .until(timeout: Timing.projectRailPopoverDelay / 4) { !hintWindows(of: window).isEmpty } || shown
        }
        try move(to: Self.away, in: window)
        shown = await Poll
            .until(timeout: Timing.projectRailPopoverDelay * 2) { !hintWindows(of: window).isEmpty } || shown
        #expect(!shown)
    }
}
