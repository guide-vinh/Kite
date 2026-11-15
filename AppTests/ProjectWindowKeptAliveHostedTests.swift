import AppKit
import CoreKit
import Foundation
@testable import Kite
import SwiftUI
import Testing

/// UX1-01 in the real `ProjectWindowView` holding three projects (fakes only): a project's views are built once and
/// kept while another project is shown, so the file tree keeps its scroll position (and its selection) across a
/// switch, and a project kept alive but hidden is not re-rendered by the other projects' switches and changes.
/// Before the fix every switch rebuilt the shown project's views (`.id`), and the tree came back scrolled to the top.
@MainActor
@Suite(.serialized)
struct ProjectWindowKeptAliveHostedTests {
    private static let treeFiles = 200
    private static let scrolledOffset: CGFloat = 600
    private let harbor = ProjectWindowsFixture.harbor
    private let meadow = ProjectWindowsFixture.meadow
    private let lantern = ProjectWindowsFixture.lantern

    private func show(_ url: URL, in id: ProjectWindowID, _ fixture: ProjectWindowsFixture, _ window: NSWindow) async {
        fixture.windows.activate(url, in: id)
        #expect(await Poll.until { window.title.contains(url.lastPathComponent) }, "\(url.lastPathComponent) is shown")
    }

    /// The scroll views of the window's file trees (a table under a scroll view), in view-tree order.
    private func treeScrollViews(in window: NSWindow) -> [NSScrollView] {
        window.layoutIfNeeded()
        var found: [NSScrollView] = []
        var pending = window.contentView.map { [$0] } ?? []
        while !pending.isEmpty {
            let view = pending.removeFirst()
            if let scrollView = view as? NSScrollView, scrollView.documentView is NSTableView {
                found.append(scrollView)
            }
            pending += view.subviews
        }
        return found
    }

    @Test func theTreeKeepsItsScrollPositionAndSelectionAcrossASwitch() async throws {
        let fixture = ProjectWindowsFixture()
        let files = (0 ..< Self.treeFiles).map { FileNodeFactory.file(String(format: "File%04d.txt", $0), in: harbor) }
        await fixture.workspace.lister.setChildren(files, of: harbor)
        let id = fixture.windows.makeWindow(with: meadow)
        fixture.windows.add(harbor, to: id) // Harbor active first.
        let view = ProjectWindowView(
            windowID: id, windows: fixture.windows, picker: fixture.picker, workspaces: fixture.workspaces
        )
        let window = SnapshotRenderer.window(with: ZStack { view }, appearance: .aqua)
        let workspace = try #require(await waitForWorkspace(harbor, in: fixture))
        #expect(await Poll.until { workspace.tree.rows.count == Self.treeFiles })
        #expect(await Poll.until { treeScrollViews(in: window).count == 1 }, "only harbor's views are built")
        let scrollView = try #require(treeScrollViews(in: window).first)
        await workspace.select(files[100].url).value
        scrollView.contentView.scroll(to: NSPoint(x: 0, y: Self.scrolledOffset))
        scrollView.reflectScrolledClipView(scrollView.contentView)

        await show(meadow, in: id, fixture, window)
        #expect(treeScrollViews(in: window).contains { $0 === scrollView }, "harbor's views are kept while hidden")
        await show(harbor, in: id, fixture, window)
        try await Task.sleep(for: SnapshotRenderer.settleTime)

        #expect(treeScrollViews(in: window).contains { $0 === scrollView }, "harbor's tree is the same view")
        #expect(scrollView.contentView.bounds.origin.y == Self.scrolledOffset, "its scroll position is kept")
        #expect(workspace.selection == files[100].url, "its selection is kept")
        window.close()
        #expect(await Poll.until { fixture.workspaces.isEmpty })
    }

    @Test func aHiddenProjectIsNotReRenderedByOtherSwitchesAndChanges() async throws {
        let fixture = ProjectWindowsFixture()
        let counts = ProjectContentRenderLog()
        let id = fixture.windows.makeWindow(with: lantern)
        fixture.windows.add(meadow, to: id)
        fixture.windows.add(harbor, to: id) // Harbor active first.
        let view = ProjectWindowView(
            windowID: id, windows: fixture.windows, picker: fixture.picker, workspaces: fixture.workspaces
        )
        let root = ZStack { view }.environment(\.projectContentRenderLog, counts)
        let window = SnapshotRenderer.window(with: root, appearance: .aqua)
        #expect(await Poll.until { window.title.contains("harbor") })
        for url in [lantern, meadow, harbor] {
            await show(url, in: id, fixture, window)
        }
        try await Task.sleep(for: SnapshotRenderer.settleTime)
        let harborWorkspace = try #require(fixture.workspace(harbor))
        counts.reset()

        await show(meadow, in: id, fixture, window)
        await show(harbor, in: id, fixture, window)
        harborWorkspace.goToLine.present(lineCount: 1) // Read by harbor's content: it re-renders.
        #expect(await Poll.until { counts.count(harbor) > 0 })
        harborWorkspace.goToLine.dismiss()
        try await Task.sleep(for: SnapshotRenderer.settleTime)

        #expect(counts.count(lantern) == 0, "lantern, hidden and idle, was not re-rendered")
        window.close()
        #expect(await Poll.until { fixture.workspaces.isEmpty })
    }

    private func waitForWorkspace(_ url: URL, in fixture: ProjectWindowsFixture) async -> WorkspaceViewModel? {
        _ = await Poll.until { fixture.workspace(url) != nil }
        return fixture.workspace(url)
    }
}
