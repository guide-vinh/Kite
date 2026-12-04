import AppKit
import CoreKit
@testable import Kite
import SwiftUI
import Testing

/// G5-C interaction pass (fakes only, hosted windows): one click on a worktree's child tile switches to it on that
/// first
/// click; one click on a linked worktree's Changes pull-down opens its menu, picking "Against main" shows that list,
/// and neither moves the keyboard. Clicks go through `NSApp.sendEvent` (`FirstClickProbe`). The measured numbers are
/// printed into the run log.
@MainActor
@Suite(.serialized)
struct WorktreeLatencyHostedTests {
    /// From the mouse-down to the switch: one SwiftUI button action (as `ProjectRailHoverClickTests`' 100 ms).
    private static let tileClickBudget: Duration = .milliseconds(100)
    /// From the mouse-down to the open menu (as the agent chevron's, `TerminalAgentPickerHostedTests`).
    private static let menuClickBudget: TimeInterval = 0.1
    private static let railWindowSize = NSSize(width: 300, height: 400)

    private let scale = EnvironmentValues().uiScale

    @Test(.tags(.timingBudget), .runsTimingBudget) func oneClickOnAChildTileSwitchesToTheWorktree() async throws {
        let fixture = ProjectRailWorktreeFixture(expanded: false)
        await fixture.load()
        let current = ProjectRailWorktreeFixture.harbor
        let content = HStack(spacing: 0) {
            ProjectRailView(viewModel: fixture.rail, current: current, errors: nil)
                .frame(width: fixture.rail.railWidth(at: scale))
                .environment(\.worktreeActions, fixture.actions)
            Spacer(minLength: 0)
        }
        let window = HostingWindowFactory.makeWindow(with: content, size: Self.railWindowSize)
        window.orderFront(nil)
        try await Task.sleep(for: SnapshotRenderer.settleTime)
        let before = window.firstResponder
        // Drawn order: harbor, its children ai-session-1 and fix-login, then atlas. Tile 1 is ai-session-1.
        let point = try centre(ofTile: 1, in: window)
        let start = ContinuousClock.now
        try FirstClickProbe.click(at: point, in: window)
        #expect(await Poll.until { !fixture.switcher.switches.isEmpty }, "the first click switches")
        #expect(fixture.switcher.switches == [.init(target: ProjectRailWorktreeFixture.session, source: current)])
        let elapsed = try #require(fixture.switcher.switchTimes.first) - start
        print("[G5-C] child tile click to switch: \(elapsed)")
        #expect(elapsed < Self.tileClickBudget, "\(elapsed)")
        #expect(window.firstResponder === before, "the click moves no keyboard focus")
        fixture.stop()
        window.close()
    }

    @Test(.tags(.timingBudget), .runsTimingBudget) func oneClickOnThePullDownOpensItAndPicksAgainstMain() async throws {
        let terminalView = FocusableView()
        var options = BranchSnapshotWindow.Options()
        options.sidebarTab = .changes
        options.sessions = [FakeTerminalSession(title: "zsh", view: terminalView)]
        options.worktreeBase = try GitWorktreeBase(
            branch: "main", mergeBase: GitCommitID(hex: "1a2b3c4d" + String(repeating: "e", count: 32)),
            tree: FakeGitSnapshotService.tree("c")
        )
        let window = try #require(await BranchSnapshotWindow(options))
        window.window.orderFront(nil)
        let workspace = window.workspace
        await workspace.baseChanges.waitUntilIdle()
        #expect(await Poll.until { workspace.baseChanges.base != nil })
        #expect(await Poll.until { terminalView.window === window.window }, "the terminal tab is up")
        try await Task.sleep(for: SnapshotRenderer.settleTime)
        window.window.makeFirstResponder(terminalView) // The keyboard is in the terminal, as while an agent works.
        // The pull-down, as an assistive app finds it: named "Changes shown" (its value is the current choice).
        let titles = [ChangesFilterText.label()]
        let control = try #require(await element(titles, in: window.window), "the pull-down")
        let frame = AccessibilityNodeInfo(node: control).screenFrame
        let point = window.window.convertPoint(fromScreen: NSPoint(x: frame.midX, y: frame.midY))
        let probe = MenuTrackingProbe()
        probe.pick = ChangesFilterText.title(.base, baseBranch: "main")
        probe.start()
        let start = ProcessInfo.processInfo.systemUptime
        try FirstClickProbe.click(at: point, in: window.window)
        #expect(await Poll.until { probe.openedAt != nil }, "the menu opened on the first click")
        probe.stop()
        let opened = try #require(probe.openedAt) - start
        print("[G5-C] pull-down click to open menu: \(Int(opened * 1000)) ms")
        #expect(opened < Self.menuClickBudget, "\(Int(opened * 1000)) ms")
        #expect(probe.items.map(\.title) == ["All changes", "Against main"])
        #expect(probe.items.first?.isChecked == true)
        #expect(await Poll.until { workspace.sessionChanges.filter == .base }, "the pick took")
        await workspace.baseChanges.waitUntilIdle()
        #expect(await Poll.until {
            if case .loaded = workspace.baseChanges.state {
                true
            } else {
                false
            }
        }, "the list against main shows")
        #expect(window.window.firstResponder === terminalView, "no focus steal: the terminal keeps the keyboard")
        await window.close()
    }

    /// Tile `index` of the collapsed rail, in window coordinates (the rail's own layout constants).
    private func centre(ofTile index: Int, in window: NSWindow) throws -> NSPoint {
        let rows = ProjectRailDropTarget.rowFrames(
            count: index + 1, top: scale.length(Layout.projectRailTopPadding),
            rowHeight: Layout.projectRailTileScale(at: scale).length(Layout.projectRailTileHeight),
            gap: Layout.projectRailTileScale(at: scale).length(Layout.projectRailTileGap)
        )
        let height = try #require(window.contentView?.bounds.height)
        let row = rows[index].offsetBy(dx: 0, dy: ProjectRailCoordinatorTile.height(at: scale, isExpanded: false))
        return NSPoint(x: scale.length(Layout.projectRailWidth) / 2, y: height - row.midY)
    }

    /// The first element labelled one of `labels` in the window's accessibility tree, once the tree has it.
    private func element(_ labels: [String], in window: NSWindow) async -> NSObject? {
        LayoutElementCollector.enableAccessibility()
        var found: NSObject?
        _ = await Poll.until {
            var visited: Set<ObjectIdentifier> = []
            found = window.contentView.flatMap { Self.find(labels, in: $0, visited: &visited) }
            return found != nil
        }
        return found
    }

    private static func find(
        _ labels: [String], in object: NSObject, visited: inout Set<ObjectIdentifier>
    ) -> NSObject? {
        guard visited.insert(ObjectIdentifier(object)).inserted else {
            return nil
        }
        let children: [Any]
        if let view = object as? NSView {
            children = (view.accessibilityChildren() ?? []) + view.subviews
        } else {
            let info = AccessibilityNodeInfo(node: object)
            if labels.contains(info.label), info.screenFrame.width > 0 {
                print("[G5-C] pull-down found as \(info.role ?? "?") \"\(info.label)\"")
                return object
            }
            children = info.children
        }
        for case let child as NSObject in children {
            if let hit = find(labels, in: child, visited: &visited) {
                return hit
            }
        }
        return nil
    }
}
