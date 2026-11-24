import AppKit
import CoreKit
@testable import Kite
import SwiftUI
import Testing

/// Step 50 W5 interaction pass in the real project window (fakes only): with pills fitted to their titles, a hover
/// then one click on a pill selects it on the first click, within the click budget, and the keyboard goes to that
/// tab's terminal; the selected pill's close button closes it on one click; while the pills scroll (agent chevron
/// hidden) a right-click on the sparkle still opens the agent menu. Clicks go through `NSApp.sendEvent`
/// (`FirstClickProbe`); the measured numbers are printed into the run log.
@MainActor
@Suite(.serialized)
struct TerminalPillInteractionHostedTests {
    /// The brief's budget from click to a visible result.
    private static let clickBudget: TimeInterval = 0.1
    private static let titles = ["Kite", "Tests", "release notes for the next version", "b"]
    private let scale = EnvironmentValues().uiScale

    @MainActor
    private struct Shot {
        let window: BranchSnapshotWindow
        let views: [FocusableView]

        var terminal: TerminalTabsViewModel {
            window.workspace.terminal
        }
    }

    private func shot(tabs count: Int) async throws -> Shot {
        let views = (0 ..< count).map { _ in FocusableView() }
        var options = BranchSnapshotWindow.Options()
        options.sidebarTab = .files
        options.sessions = views.enumerated().map { index, view in
            FakeTerminalSession(title: "zsh — \(Self.titles[index % Self.titles.count]) \(index)", view: view)
        }
        let window = try #require(await BranchSnapshotWindow(options))
        window.window.orderFront(nil)
        let shot = Shot(window: window, views: views)
        await SnapshotSessions.openTabs(count, in: shot.terminal)
        try await Task.sleep(for: SnapshotRenderer.settleTime)
        return shot
    }

    /// The pills' frames in window coordinates, leading first: the hover probes right above the terminal.
    private func pills(in shot: Shot) throws -> [NSRect] {
        let host = try #require(shot.terminal.selectedTab?.hostedView?.superview)
        let terminalFrame = host.convert(host.bounds, to: nil)
        let panelLeading = terminalFrame.minX - Layout.terminalContentHorizontalPadding
        return FirstClickProbe.views(of: HoverRecheckView.self, under: shot.window.window.contentView)
            .map { $0.convert($0.bounds, to: nil) }
            .filter { $0.minY >= terminalFrame.maxY && $0.minX >= panelLeading }
            .sorted { $0.minX < $1.minX }
    }

    /// The pointer arrives first (moves in the window), as a user's does before clicking.
    private func hover(at point: NSPoint, in window: NSWindow) throws {
        for step in [CGFloat(-6), -3, 0] {
            let event = try #require(NSEvent.mouseEvent(
                with: .mouseMoved, location: NSPoint(x: point.x + step, y: point.y), modifierFlags: [],
                timestamp: ProcessInfo.processInfo.systemUptime, windowNumber: window.windowNumber, context: nil,
                eventNumber: 0, clickCount: 0, pressure: 0
            ))
            window.sendEvent(event)
        }
    }

    @Test(.tags(.timingBudget), .runsTimingBudget)
    func oneClickOnAFittedPillSelectsItWithTheKeyboardInItsTerminal() async throws {
        let shot = try await shot(tabs: Self.titles.count)
        let frames = try pills(in: shot)
        try #require(frames.count == Self.titles.count)
        #expect(frames[1].width < Layout.terminalTabMinWidth.base, "short titles are not padded")
        let target = shot.terminal.tabs[1]
        #expect(shot.terminal.selectedTabID != target.id)
        let point = NSPoint(x: frames[1].midX, y: frames[1].midY)
        #expect(try FirstClickProbe.takesFirstClick(at: point, in: shot.window.window))
        try hover(at: point, in: shot.window.window)
        let start = ProcessInfo.processInfo.systemUptime
        try FirstClickProbe.click(at: point, in: shot.window.window)
        #expect(await Poll.until { shot.terminal.selectedTabID == target.id }, "one click selects")
        let elapsed = ProcessInfo.processInfo.systemUptime - start
        print("[x5b] pill click to selection: \(Int(elapsed * 1000)) ms")
        #expect(elapsed < Self.clickBudget, "\(Int(elapsed * 1000)) ms")
        #expect(await Poll.until { shot.window.window.firstResponder === shot.views[1] }, "the keyboard follows")
        // The strip did not re-flow under the pointer: the clicked pill is where it was.
        #expect(try pills(in: shot)[1] == frames[1])
        await shot.window.close()
    }

    @Test func oneClickOnTheSelectedPillsCloseButtonClosesIt() async throws {
        let shot = try await shot(tabs: Self.titles.count)
        let frames = try pills(in: shot)
        let selected = try #require(shot.terminal.tabs.firstIndex { $0.id == shot.terminal.selectedTabID })
        let pill = frames[selected]
        // The close glyph's centre: half a glyph inside the pill's trailing padding.
        let inset = scale.length(Layout.terminalPillHorizontalPadding) + scale
            .length(Layout.editorTabCloseGlyphSize) / 2
        let point = NSPoint(x: pill.maxX - inset, y: pill.midY)
        try hover(at: point, in: shot.window.window)
        let start = ProcessInfo.processInfo.systemUptime
        try FirstClickProbe.click(at: point, in: shot.window.window)
        #expect(await Poll.until { shot.terminal.tabs.count == Self.titles.count - 1 }, "one click closes")
        print("[x5b] close click to closed: \(Int((ProcessInfo.processInfo.systemUptime - start) * 1000)) ms")
        await shot.window.close()
    }

    /// Enough tabs to scroll: the chevron is gone, and a right-click on the sparkle (right after the overflow button
    /// and "+") opens the agent menu.
    @Test func whileThePillsScrollARightClickOnTheSparkleOpensTheAgentMenu() async throws {
        let shot = try await shot(tabs: 16)
        shot.terminal.select(id: shot.terminal.tabs[0].id)
        try await Task.sleep(for: SnapshotRenderer.settleTime)
        let scroller = try #require(FirstClickProbe.view(of: NSScrollView.self, under: shot.window.window.contentView) {
            $0.frame.height <= scale.length(Layout.terminalHeaderHeight)
        })
        let viewport = scroller.convert(scroller.bounds, to: nil)
        let spacing = scale.length(Layout.terminalPillSpacing)
        let icon = scale.length(Layout.iconButtonSize)
        // Viewport, the "»N" button, "+", then the sparkle.
        let sparkle = NSPoint(x: viewport.maxX + 3 * spacing + 2 * icon + icon / 2, y: viewport.midY)
        try hover(at: sparkle, in: shot.window.window)
        let probe = MenuTrackingProbe()
        probe.start()
        let start = ProcessInfo.processInfo.systemUptime
        try rightClick(at: sparkle, in: shot.window.window)
        #expect(await Poll.until { probe.openedAt != nil }, "the menu opened")
        probe.stop()
        let opened = try #require(probe.openedAt) - start
        print("[x5b] overflow right-click to open menu: \(Int(opened * 1000)) ms")
        #expect(probe.items.map(\.title).first == "Claude Code")
        #expect(shot.terminal.tabs.count == 16, "a right-click starts nothing")
        await shot.window.close()
    }

    /// As `TerminalAgentPickerHostedTests`: the right mouse-down goes to the view the window's hit test returns.
    private func rightClick(at point: NSPoint, in window: NSWindow) throws {
        let time = ProcessInfo.processInfo.systemUptime
        let event = { (type: NSEvent.EventType, time: TimeInterval) in
            try #require(NSEvent.mouseEvent(
                with: type, location: point, modifierFlags: [], timestamp: time, windowNumber: window.windowNumber,
                context: nil, eventNumber: 0, clickCount: 1, pressure: type == .rightMouseDown ? 1 : 0
            ))
        }
        try window.postEvent(event(.rightMouseUp, time + 0.05), atStart: false)
        let hit = try #require(FirstClickProbe.hit(at: point, in: window))
        try hit.rightMouseDown(with: event(.rightMouseDown, time))
    }
}
