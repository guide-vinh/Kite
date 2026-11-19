import AppKit
import CoreKit
import Foundation
@testable import Kite
import os
import SwiftUI
import Testing

/// The real `ProjectWindowView` with the project rail (expanded), holding two projects (step 42 verify finding 10):
/// harbor's terminal maximized, switching to meadow through the rail and back keeps harbor maximized (main pane hidden,
/// the rail collapsed, MAX-rail) and leaves meadow's layout alone (main pane, rail expanded): Maximize Terminal stays
/// per project; harbor's tree expansion and Changes selection survive the switch.
@MainActor
struct ProjectWindowSwitchMaximizeHostedTests {
    private let harbor = ProjectWindowsFixture.harbor
    private let meadow = ProjectWindowsFixture.meadow
    /// Allowed difference between frames (pixel rounding).
    private let tolerance: CGFloat = 1

    /// The main area's split view (main over bottom panel) of the window's shown project (a hidden project's views
    /// stay in the window, hidden in AppKit, UX1-01).
    private func mainSplit(in window: NSWindow) -> NSSplitView? {
        var pending = window.contentView.map { [$0] } ?? []
        while !pending.isEmpty {
            let view = pending.removeFirst()
            if let split = view as? LayoutNotifyingSplitView, !split.isHiddenOrHasHiddenAncestor {
                return split
            }
            pending += view.subviews
        }
        return nil
    }

    /// Whether the shown project's main pane is hidden, and its split view starts after the collapsed rail but before
    /// the expanded rail column's end (maximized, the rail stays, drawn collapsed: MAX-rail).
    private func showsMaximized(_ window: NSWindow, railColumn: CGFloat) -> Bool {
        window.layoutIfNeeded()
        guard let split = mainSplit(in: window), let main = split.arrangedSubviews.first else {
            return false
        }
        let minX = split.convert(split.bounds, to: nil).minX
        return main.isHidden && minX >= Layout.projectRailWidth.base - tolerance && minX < railColumn - tolerance
    }

    private func showsNormalLayout(_ window: NSWindow, railColumn: CGFloat) -> Bool {
        window.layoutIfNeeded()
        guard let split = mainSplit(in: window), let main = split.arrangedSubviews.first else {
            return false
        }
        return !main.isHidden && split.convert(split.bounds, to: nil).minX >= railColumn - tolerance
    }

    private func rail(_ fixture: ProjectWindowsFixture, sleeper: FakeSleeper) -> ProjectRailViewModel {
        let settings = FakeSettingsStore()
        settings.set(true, for: AppSettings.projectRailIsExpanded) // Maximized, the rail is drawn collapsed anyway.
        return ProjectRailViewModel(
            source: fixture.workspaces, switcher: fixture.coordinator, revealer: FakeFileRevealer(),
            pasteboard: FakePasteboardWriter(), opener: FakeProjectOpener(), settings: settings,
            announcer: FakeProjectRailAnnouncer(),
            logger: Logger(subsystem: "kite.tests", category: "ProjectWindowSwitchMaximizeHostedTests"),
            sleep: { try await sleeper.sleep($0) }
        )
    }

    @Test func aMaximizedProjectStaysMaximizedWithItsTreeAndChangesAcrossASwitch() async throws {
        let status = GitStatusFactory.status(
            changes: [GitStatusFactory.change("notes.md", worktree: .modified)], root: harbor
        )
        let fixture = ProjectWindowsFixture(gitResult: .success(status))
        let sources = FileNodeFactory.folder("Sources", in: harbor)
        await fixture.workspace.lister.setChildren([sources], of: harbor)
        let id = fixture.windows.makeWindow(with: meadow)
        fixture.windows.add(harbor, to: id) // Harbor active first.
        let rail = rail(fixture, sleeper: FakeSleeper())
        let railColumn = CGFloat(rail.columnWidth(at: .medium))
        let view = ProjectWindowView(
            windowID: id, windows: fixture.windows, picker: fixture.picker, workspaces: fixture.workspaces, rail: rail
        )
        let window = SnapshotRenderer.window(with: ZStack { view }, appearance: .aqua)
        #expect(await Poll.until { fixture.workspace(harbor)?.tree.rows.contains { $0.id == sources.url } == true })
        let harborWorkspace = try #require(fixture.workspace(harbor))
        let meadowWorkspace = try #require(fixture.workspace(meadow))
        await harborWorkspace.tree.toggleExpansion(of: sources)
        #expect(harborWorkspace.tree.isExpanded(sources.url))
        #expect(await Poll.until { harborWorkspace.changes.presentation?.sections.isEmpty == false })
        let row = try #require(harborWorkspace.changes.presentation?.sections.first?.rows.first)
        harborWorkspace.changes.userSelected([row.rowID])

        harborWorkspace.toggleTerminalMaximized()
        #expect(await Poll.until { showsMaximized(window, railColumn: railColumn) }, "harbor maximized, rail collapsed")

        rail.switchTo(meadow, from: harbor) // A rail tile's click.
        #expect(await Poll.until { window.title.contains("meadow") }, "meadow is shown")
        #expect(!meadowWorkspace.toolWindows.isTerminalMaximized)
        #expect(
            await Poll.until { showsNormalLayout(window, railColumn: railColumn) }, "meadow: main pane, rail expanded"
        )

        fixture.windows.activate(harbor, in: id)
        #expect(await Poll.until { window.title.contains("harbor") }, "harbor is shown again")
        #expect(harborWorkspace.toolWindows.isTerminalMaximized)
        #expect(await Poll.until { showsMaximized(window, railColumn: railColumn) }, "rebuilt views stay maximized")
        #expect(!meadowWorkspace.toolWindows.isTerminalMaximized)
        #expect(harborWorkspace.tree.isExpanded(sources.url), "tree expansion kept")
        #expect(harborWorkspace.changes.selection == [row.rowID], "Changes selection kept")

        window.close()
        #expect(await Poll.until { fixture.workspaces.isEmpty })
    }
}
