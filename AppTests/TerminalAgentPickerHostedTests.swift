import AppKit
import CoreKit
@testable import Kite
import SwiftUI
import Testing

/// Step 50 A2 interaction pass in the real project window (fakes only): a hover then one click on the sparkle starts
/// the last-used agent; a hover then one click on the chevron opens the agent menu, and a right-click on the sparkle
/// opens the same menu; picking from it starts that agent; after each, the keyboard is in the new tab's terminal.
/// Clicks go through `NSApp.sendEvent` (`FirstClickProbe`; the test app is never active, so each is also the click
/// that would activate the window). Click budget: about 100 ms from the mouse-down to the new tab or the open menu
/// (brief 50-peer-x5a); for the sparkle, the click path's own time (`ClickPathTimer`: the event's handling plus the
/// action it queued, without the wait for a main actor that parallel suites keep busy, brief 50-peer-f2); the
/// measured numbers are printed into the run log.
@MainActor
@Suite(.serialized)
struct TerminalAgentPickerHostedTests {
    /// The brief's budget from click to a visible result.
    private static let clickBudget: TimeInterval = 0.1
    /// Tabs open before each click.
    private static let openTabs = 2
    private let scale = EnvironmentValues().uiScale

    @MainActor
    private struct Shot {
        let window: BranchSnapshotWindow
        let views: [FocusableView]

        var terminal: TerminalTabsViewModel {
            window.workspace.terminal
        }

        var locator: FakeAIToolLocator? {
            terminal.aiSession.toolLocator as? FakeAIToolLocator
        }
    }

    /// The window with two tabs open, each new tab's terminal a focusable view; Codex is not on the login PATH.
    private func shot() async throws -> Shot {
        let views = (0 ..< Self.openTabs + 2).map { _ in FocusableView() }
        var options = BranchSnapshotWindow.Options()
        options.sidebarTab = .files
        options.sessions = views.enumerated().map { FakeTerminalSession(title: "zsh — \($0.offset)", view: $0.element) }
        let window = try #require(await BranchSnapshotWindow(options))
        window.window.orderFront(nil)
        let shot = Shot(window: window, views: views)
        await SnapshotSessions.openTabs(Self.openTabs, in: shot.terminal)
        shot.locator?.results = [AIAgentChoice.codexCommand: .notFound]
        await shot.terminal.refreshAgentAvailability()
        try await Task.sleep(for: SnapshotRenderer.settleTime)
        return shot
    }

    /// The sparkle's and the chevron's centres in window coordinates: right after "+", which follows the last pill.
    private func controls(in shot: Shot) throws -> (sparkle: NSPoint, chevron: NSPoint) {
        let host = try #require(shot.views[0].superview)
        let terminalFrame = host.convert(host.bounds, to: nil)
        let probes = FirstClickProbe.views(of: HoverRecheckView.self, under: shot.window.window.contentView)
        let panelLeading = terminalFrame.minX - Layout.terminalContentHorizontalPadding
        let pills = probes.map { $0.convert($0.bounds, to: nil) }
            .filter { $0.minY >= terminalFrame.maxY && $0.minX >= panelLeading }
            .sorted { $0.minX < $1.minX }
        let last = try #require(pills.last)
        let spacing = scale.length(Layout.terminalPillSpacing)
        let icon = scale.length(Layout.iconButtonSize)
        let sparkleMinX = last.maxX + spacing + icon + spacing
        return (
            NSPoint(x: sparkleMinX + icon / 2, y: last.midY),
            NSPoint(x: sparkleMinX + icon + scale.length(Layout.terminalAgentChevronWidth) / 2, y: last.midY)
        )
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

    private static func ms(_ interval: TimeInterval) -> Int {
        Int(interval * 1000)
    }

    private func rightClick(at point: NSPoint, in window: NSWindow) throws {
        let time = ProcessInfo.processInfo.systemUptime
        let event = { (type: NSEvent.EventType, time: TimeInterval) in
            try #require(NSEvent.mouseEvent(
                with: type, location: point, modifierFlags: [], timestamp: time, windowNumber: window.windowNumber,
                context: nil, eventNumber: 0, clickCount: 1, pressure: type == .rightMouseDown ? 1 : 0
            ))
        }
        try window.postEvent(event(.rightMouseUp, time + 0.05), atStart: false)
        // To the view the window's hit test returns, as the window delivers a right mouse-down: `NSApp.sendEvent`
        // does not open a context menu in the never-active test app (seen: the hosting view's `menu(for:)` lists the
        // agents, but no menu tracked within 5 s).
        let hit = try #require(FirstClickProbe.hit(at: point, in: window))
        try hit.rightMouseDown(with: event(.rightMouseDown, time))
    }

    private func expectKeyboardInNewTab(_ shot: Shot, tabCount: Int) async {
        #expect(await Poll.until { shot.terminal.tabs.count == tabCount }, "a new tab")
        let view = shot.views[tabCount - 1]
        #expect(await Poll.until { shot.window.window.firstResponder === view }, "the keyboard is in its terminal")
        try? await Task.sleep(for: SnapshotRenderer.settleTime) // Room for a late focus change that must not win.
        #expect(shot.window.window.firstResponder === view)
    }

    @Test(.tags(.timingBudget), .runsTimingBudget) func oneClickOnTheSparkleStartsTheLastUsedAgent() async throws {
        let shot = try await shot()
        shot.terminal.aiSession.settings.set(.codex, for: AppSettings.aiLastUsedAgent)
        let point = try controls(in: shot).sparkle
        #expect(try FirstClickProbe.takesFirstClick(at: point, in: shot.window.window))
        try hover(at: point, in: shot.window.window)
        let settings = try #require(shot.terminal.aiSession.settings as? FakeSettingsStore)
        let timer = ClickPathTimer(settings: settings) { _ = shot.terminal.tabs }
        try timer.click { try FirstClickProbe.click(at: point, in: shot.window.window) }
        #expect(await Poll.until { shot.terminal.tabs.count == Self.openTabs + 1 }, "one click opens the tab")
        let path = try #require(timer.path, "the tab change was seen")
        print(
            "[x5a] sparkle click to new tab: \(Self.ms(path.own)) ms own (handling \(Self.ms(path.handling)), action "
                + "\(Self.ms(path.action))), \(Self.ms(path.queued)) ms queued, \(Self.ms(path.total)) ms in all"
        )
        #expect(path.own < Self.clickBudget, "\(Self.ms(path.own)) ms")
        await expectKeyboardInNewTab(shot, tabCount: Self.openTabs + 1)
        let session = shot.terminal.selectedTab?.session as? FakeTerminalSession
        #expect(session?.configuration?.startupCommand == "codex")
        await shot.window.close()
    }

    /// The chevron opens the menu on the first click, with Codex disabled as not found and Claude Code checked.
    @Test(.tags(.timingBudget), .runsTimingBudget) func oneClickOnTheChevronOpensTheMenu() async throws {
        let shot = try await shot()
        let point = try controls(in: shot).chevron
        try hover(at: point, in: shot.window.window)
        let probe = MenuTrackingProbe()
        probe.start()
        let start = ProcessInfo.processInfo.systemUptime
        try FirstClickProbe.click(at: point, in: shot.window.window)
        #expect(await Poll.until { probe.openedAt != nil }, "the menu opened")
        probe.stop()
        let opened = try #require(probe.openedAt) - start
        print("[x5a] chevron click to open menu: \(Int(opened * 1000)) ms")
        #expect(opened < Self.clickBudget, "\(Int(opened * 1000)) ms")
        #expect(probe.items == [
            .init(title: "Claude Code", isEnabled: true, isChecked: true),
            .init(title: "Codex — not found", isEnabled: false, isChecked: false),
            .init(title: "Custom — set it in Settings → General", isEnabled: false, isChecked: false),
        ])
        #expect(shot.terminal.tabs.count == Self.openTabs, "opening the menu starts nothing")
        await shot.window.close()
    }

    @Test(.tags(.timingBudget), .runsTimingBudget) func aRightClickOnTheSparkleOpensTheSameMenu() async throws {
        let shot = try await shot()
        let point = try controls(in: shot).sparkle
        try hover(at: point, in: shot.window.window)
        let probe = MenuTrackingProbe()
        probe.start()
        let start = ProcessInfo.processInfo.systemUptime
        try rightClick(at: point, in: shot.window.window)
        #expect(await Poll.until { probe.openedAt != nil }, "the menu opened")
        probe.stop()
        let opened = try #require(probe.openedAt) - start
        print("[x5a] right-click to open menu: \(Int(opened * 1000)) ms")
        #expect(opened < Self.clickBudget, "\(Int(opened * 1000)) ms")
        #expect(probe.items.map(\.title) == [
            "Claude Code",
            "Codex — not found",
            "Custom — set it in Settings → General",
        ])
        #expect(probe.items.map(\.isEnabled) == [true, false, false])
        #expect(shot.terminal.tabs.count == Self.openTabs, "a right-click starts nothing")
        await shot.window.close()
    }

    /// Picking from the chevron's menu starts that agent, remembers it, and puts the keyboard in the new tab.
    @Test func pickingFromTheMenuStartsTheAgentWithTheKeyboardInIt() async throws {
        let shot = try await shot()
        shot.locator?.results = [:] // Codex found now.
        await shot.terminal.refreshAgentAvailability()
        try await Task.sleep(for: SnapshotRenderer.settleTime)
        let point = try controls(in: shot).chevron
        let probe = MenuTrackingProbe()
        probe.pick = "Codex"
        probe.start()
        try FirstClickProbe.click(at: point, in: shot.window.window)
        #expect(await Poll.until { probe.openedAt != nil }, "the menu opened")
        probe.stop()
        await expectKeyboardInNewTab(shot, tabCount: Self.openTabs + 1)
        let session = shot.terminal.selectedTab?.session as? FakeTerminalSession
        #expect(session?.configuration?.startupCommand == "codex")
        #expect(shot.terminal.aiSession.settings.value(for: AppSettings.aiLastUsedAgent) == .codex)
        await shot.window.close()
    }

    /// ⇧⌘T's menu item calls `newAISession()` (its key reaching that item is `KeymapKeyDispatchTests`): the new tab
    /// has the keyboard too.
    @Test func theShortcutsActionPutsTheKeyboardInTheNewTab() async throws {
        let shot = try await shot()
        shot.terminal.newAISession()
        await expectKeyboardInNewTab(shot, tabCount: Self.openTabs + 1)
        await shot.window.close()
    }
}
