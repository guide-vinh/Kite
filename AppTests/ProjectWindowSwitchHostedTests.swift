import AppKit
import CoreKit
import Foundation
@testable import Kite
import SwiftUI
import Testing

/// The real `ProjectWindowView` holding two projects (brief 42c, decision 5): switching shows the other project's views
/// and back, and nothing of either project is restarted or reloaded: the same workspaces, the same terminal tab with
/// its
/// running session (started once, never terminated), the same editor tab, no second terminal session.
@MainActor
struct ProjectWindowSwitchHostedTests {
    private let harbor = ProjectWindowsFixture.harbor
    private let meadow = ProjectWindowsFixture.meadow

    @Test func aRunningTerminalAndEditorTabsSurviveSwitchingAwayAndBack() async throws {
        let sessions = [FakeTerminalSession(title: "harbor"), FakeTerminalSession(title: "meadow")]
        let fixture = ProjectWindowsFixture(sessions: sessions)
        let file = harbor.appending(path: "notes.md", directoryHint: .notDirectory)
        fixture.workspace.textFiles.setText("# Notes\n", at: file, fingerprint: FakeTextFileService.fingerprint(8))
        let id = fixture.windows.makeWindow(with: meadow)
        fixture.windows.add(harbor, to: id) // Harbor active first.
        let view = ProjectWindowView(
            windowID: id, windows: fixture.windows, picker: fixture.picker, workspaces: fixture.workspaces
        )
        let window = SnapshotRenderer.window(with: ZStack { view }, appearance: .aqua)
        #expect(await Poll.until { fixture.workspace(harbor)?.terminal.tabs.count == 1 })
        let harborWorkspace = try #require(fixture.workspace(harbor))
        let meadowWorkspace = try #require(fixture.workspace(meadow), "every project of the window is claimed")
        await harborWorkspace.editorTabs.open(file, mode: .permanent)
        let tabID = try #require(harborWorkspace.terminal.tabs.first?.id)
        let editorTabs = harborWorkspace.editorTabs.tabs.map(\.id)
        #expect(editorTabs.count == 1)

        fixture.windows.activate(meadow, in: id)
        #expect(await Poll.until { meadowWorkspace.terminal.tabs.count == 1 }, "meadow's panel appeared")
        fixture.windows.activate(harbor, in: id)
        #expect(await Poll.until { window.title.contains("harbor") }, "harbor is shown again")

        #expect(fixture.workspace(harbor) === harborWorkspace)
        #expect(fixture.workspace(meadow) === meadowWorkspace)
        #expect(harborWorkspace.terminal.tabs.map(\.id) == [tabID])
        #expect(sessions[0].startCount == 1)
        #expect(sessions[0].terminateCount == 0)
        #expect(fixture.sessionProvider.sessions.count == 2, "no session was restarted")
        #expect(harborWorkspace.editorTabs.tabs.map(\.id) == editorTabs)
        #expect(fixture.workspace.textFiles.loads.filter { $0 == file }.count == 1, "the editor tab was not reloaded")

        window.close()
        #expect(await Poll.until { fixture.workspaces.isEmpty }, "closing the window closes all its projects")
        #expect(sessions.allSatisfy { $0.terminateCount == 1 })
        #expect(fixture.windows.record(for: id) == nil)
    }

    /// Brief 42 Peer 4: switching harbor → meadow → harbor restarts none of harbor's background work (one root listing,
    /// one index build, one watcher stream), harbor's watcher keeps feeding its tree while meadow is shown, and closing
    /// the window ends both projects' streams.
    @Test func switchingRestartsNoBackgroundWorkAndAHiddenProjectStillWatches() async throws {
        let fixture = ProjectWindowsFixture()
        let id = fixture.windows.makeWindow(with: meadow)
        fixture.windows.add(harbor, to: id) // Harbor active first.
        let view = ProjectWindowView(
            windowID: id, windows: fixture.windows, picker: fixture.picker, workspaces: fixture.workspaces
        )
        let window = SnapshotRenderer.window(with: ZStack { view }, appearance: .aqua)
        let lister = fixture.workspace.lister
        let index = fixture.workspace.fileIndex
        #expect(await Poll.until { fixture.workspace(harbor)?.fileIndex.isReady == true })
        let harborWorkspace = try #require(fixture.workspace(harbor))
        #expect(
            await Poll.until { fixture.workspace(meadow)?.fileIndex.isReady == true },
            "meadow started while hidden"
        )
        let harborListings = await lister.listCount(of: harbor)

        fixture.windows.activate(meadow, in: id)
        #expect(await Poll.until { window.title.contains("meadow") }, "meadow is shown")
        await lister.clearLog()
        fixture.workspace.watcher.send(Self.change(in: harbor), to: harbor)
        #expect(
            await Poll.until { await lister.listedPaths == [FakeDirectoryLister.path(harbor)] },
            "an event while harbor is hidden reaches its tree"
        )
        fixture.windows.activate(harbor, in: id)
        #expect(await Poll.until { window.title.contains("harbor") }, "harbor is shown again")
        try await Task.sleep(for: SnapshotRenderer.settleTime) // Room for a restart that must not happen.

        #expect(await lister.listedPaths.count == 1, "no re-listing on switch (\(harborListings) at start)")
        #expect(await index.rebuildRoots.filter { $0 == harbor }.count == 1, "harbor's index built once")
        #expect(await index.rebuildRoots.filter { $0 == meadow }.count == 1, "meadow's index built once")
        #expect(fixture.workspace.watcher.roots.filter { $0 == harbor }.count == 1, "one stream for harbor")
        #expect(fixture.workspace.watcher.terminatedCount == 0)
        #expect(fixture.workspace(harbor) === harborWorkspace)

        window.close()
        #expect(await Poll.until { fixture.workspaces.isEmpty })
        #expect(await Poll.until { fixture.workspace.watcher.terminatedCount == 2 }, "closing ends both streams")
    }

    private static func change(in directory: URL) -> FileChangeEvent {
        FileChangeEvent(directories: [directory], gitMetadataChanged: false, requiresRescan: false)
    }
}
