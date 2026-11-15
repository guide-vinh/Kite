import AppKit
import CoreKit
import Foundation
@testable import Kite
import os
import SwiftUI
import Testing

/// The real `ProjectWindowView` with the project rail, holding two projects (step 42 verify finding 10): harbor's
/// terminal maximized, switching to meadow and back keeps harbor maximized (main pane and rail hidden after its views
/// are rebuilt) and leaves meadow's layout alone; harbor's tree expansion and Changes selection survive the switch.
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

    /// Whether the shown project's main pane is hidden, and its split view starts before the rail column's end (the
    /// rail column is gone: maximized, the split is the window's only column).
    private func showsMaximized(_ window: NSWindow, railColumn: CGFloat) -> Bool {
        window.layoutIfNeeded()
        guard let split = mainSplit(in: window), let main = split.arrangedSubviews.first else {
            return false
        }
        return main.isHidden && split.convert(split.bounds, to: nil).minX < railColumn - tolerance
    }

    private func showsNormalLayout(_ window: NSWindow, railColumn: CGFloat) -> Bool {
        window.layoutIfNeeded()
        guard let split = mainSplit(in: window), let main = split.arrangedSubviews.first else {
            return false
        }
        return !main.isHidden && split.convert(split.bounds, to: nil).minX >= railColumn - tolerance
    }

    private func rail(_ fixture: ProjectWindowsFixture, sleeper: FakeSleeper) -> ProjectRailViewModel {
        ProjectRailViewModel(
            source: fixture.workspaces, switcher: fixture.coordinator, revealer: FakeFileRevealer(),
            pasteboard: FakePasteboardWriter(), opener: FakeProjectOpener(), settings: FakeSettingsStore(),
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
        #expect(await Poll.until { showsMaximized(window, railColumn: railColumn) }, "harbor maximized, rail hidden")

        fixture.windows.activate(meadow, in: id)
        #expect(await Poll.until { window.title.contains("meadow") }, "meadow is shown")
        #expect(!meadowWorkspace.toolWindows.isTerminalMaximized)
        #expect(await Poll.until { showsNormalLayout(window, railColumn: railColumn) }, "meadow: main pane and rail")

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
