import AppKit
import Foundation
@testable import Kite
import Testing

/// A search-result open (`WorkspaceViewModel.open(url:line:column:length:)`) whose file is still loading when a newer
/// selection happens neither opens nor selects anything when it finishes: the newer selection keeps the main area
/// and the tree selection. The late file's load is held by the fake until released.
@MainActor
struct SearchResultOpenOrderTests {
    private let root = URL(filePath: "/project", directoryHint: .isDirectory)
    private let late = EditorFixture.file
    private let newer = EditorFixture.other

    /// A workspace with `newer` open (loaded) in a permanent tab and the next load of `late` held.
    private func workspace() async -> (WorkspaceFixture, WorkspaceViewModel) {
        let fixture = WorkspaceFixture()
        fixture.textFiles.setText("one\ntwo\n", at: late, fingerprint: FakeTextFileService.fingerprint(1))
        fixture.textFiles.setText("alpha\nbeta\n", at: newer, fingerprint: FakeTextFileService.fingerprint(2))
        let workspace = fixture.makeWorkspace(project: root)
        await workspace.editorTabs.open(newer, mode: .permanent)
        fixture.textFiles.hold(late)
        return (fixture, workspace)
    }

    /// Starts the result open of `late` and waits until its load is held.
    private func startLateOpen(
        _ fixture: WorkspaceFixture,
        _ workspace: WorkspaceViewModel
    ) async -> Task<Void, Never> {
        let task = workspace.open(url: late, line: 2, column: 1, length: 3)
        #expect(await Poll.until { fixture.textFiles.loads.contains(late) })
        return task
    }

    private func expectNewerKeepsTheMainArea(_ workspace: WorkspaceViewModel) {
        #expect(workspace.editorTabs.activeTab?.url == newer)
        #expect(workspace.selection == newer)
        #expect(workspace.editorTabs.tab(for: late) == nil, "the late open neither opens a tab nor activates one")
    }

    @Test func aNewerTreeSelectionWinsOverALateResultOpen() async {
        let (fixture, workspace) = await workspace()
        let lateOpen = await startLateOpen(fixture, workspace)
        await workspace.select(newer).value
        fixture.textFiles.releaseLoads()
        await lateOpen.value
        expectNewerKeepsTheMainArea(workspace)
    }

    @Test func aNewerTabActivationWinsOverALateResultOpen() async throws {
        let (fixture, workspace) = await workspace()
        let tab = try #require(workspace.editorTabs.tab(for: newer))
        let lateOpen = await startLateOpen(fixture, workspace)
        await workspace.editorTabs.activate(tab.id)
        fixture.textFiles.releaseLoads()
        await lateOpen.value
        expectNewerKeepsTheMainArea(workspace)
    }

    @Test func aNewerResultOpenWinsAndSelectsItsOwnRange() async throws {
        let (fixture, workspace) = await workspace()
        let lateOpen = await startLateOpen(fixture, workspace)
        await workspace.open(url: newer, line: 2, column: 1, length: 4).value
        fixture.textFiles.releaseLoads()
        await lateOpen.value
        expectNewerKeepsTheMainArea(workspace)
        let editor = try #require(workspace.editorTabs.activeEditor)
        let document = try #require(editor.document)
        let hosted = try #require(HostedEditor(document: document, editor: editor))
        defer { hosted.close() }
        #expect((hosted.textView.string as NSString).substring(with: hosted.textView.selectedRange()) == "beta")
    }

    @Test func withoutANewerSelectionTheLateOpenStillOpensAtItsPosition() async throws {
        let (fixture, workspace) = await workspace()
        let lateOpen = await startLateOpen(fixture, workspace)
        fixture.textFiles.releaseLoads()
        await lateOpen.value
        #expect(workspace.editorTabs.activeTab?.url == late)
        #expect(workspace.selection == late)
        let editor = try #require(workspace.editorTabs.activeEditor)
        let document = try #require(editor.document)
        let hosted = try #require(HostedEditor(document: document, editor: editor))
        defer { hosted.close() }
        #expect((hosted.textView.string as NSString).substring(with: hosted.textView.selectedRange()) == "two")
    }
}
