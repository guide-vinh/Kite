import CoreKit
import Foundation
@testable import Kite
import Testing

/// The workspace's search wiring: the Quick Open index lifecycle (built after the tree's first listing, events
/// forwarded, toggle → rebuild), the Find in Files searcher choice and the result actions.
@MainActor
struct WorkspaceSearchTests {
    private let root = URL(filePath: "/project", directoryHint: .isDirectory)

    private func prepare(_ fixture: WorkspaceFixture) async {
        await fixture.lister.setChildren([
            FileNodeFactory.folder("src", in: root),
            FileNodeFactory.file("README.md", in: root),
        ], of: root)
    }

    private func started(_ workspace: WorkspaceViewModel) async -> Task<Void, Never> {
        let task = Task { await workspace.start() }
        #expect(await Poll.until { workspace.tree.isRootLoaded })
        return task
    }

    @Test func indexIsBuiltAfterTheFirstListingWithTheTreeToggles() async {
        let fixture = WorkspaceFixture(gitResult: .success(GitStatusFactory.status(root: root)))
        await prepare(fixture)
        fixture.store.set(true, for: AppSettings.showHiddenFiles)
        await fixture.lister.hold()
        let workspace = fixture.makeWorkspace(project: root)
        let task = Task { await workspace.start() }
        defer { task.cancel() }
        try? await Task.sleep(for: .milliseconds(50)) // `try?`: a cancelled sleep only shortens the wait.
        #expect(await fixture.fileIndex.rebuilds.isEmpty) // The listing is held: no index yet.
        #expect(workspace.quickOpen.isIndexing)
        await fixture.lister.release()
        #expect(await Poll.until { workspace.fileIndex.isReady })
        #expect(await fixture.fileIndex.rebuilds == [FileIndexOptions(includeHidden: true, respectsGitignore: true)])
        #expect(await fixture.fileIndex.rebuildRoots == [root])
        #expect(fixture.indexFactoryCalls.withLock { $0 } == ["git"]) // git is ready: `ls-files` is handed over.
        #expect(!workspace.quickOpen.isIndexing)
    }

    @Test func fileEventsAreForwardedToTheIndex() async {
        let fixture = WorkspaceFixture()
        await prepare(fixture)
        let workspace = fixture.makeWorkspace(project: root)
        let task = await started(workspace)
        defer { task.cancel() }
        #expect(await Poll.until { workspace.fileIndex.isReady })
        let event = FileChangeEvent(
            directories: [root.appending(path: "src", directoryHint: .isDirectory)],
            gitMetadataChanged: false, requiresRescan: false
        )
        await workspace.handle(event)
        await workspace.fileIndex.waitUntilIdle()
        #expect(await fixture.fileIndex.events == [event])
    }

    @Test func toggleChangeRebuildsWithTheNewOptions() async {
        let fixture = WorkspaceFixture()
        await prepare(fixture)
        let workspace = fixture.makeWorkspace(project: root)
        let task = await started(workspace)
        defer { task.cancel() }
        #expect(await Poll.until { workspace.fileIndex.isReady })
        await workspace.tree.setShowHiddenFiles(true)
        await workspace.tree.setRespectGitignore(false)
        await workspace.fileIndex.waitUntilIdle()
        #expect(await fixture.fileIndex.rebuilds == [
            FileIndexOptions(includeHidden: false, respectsGitignore: true),
            FileIndexOptions(includeHidden: true, respectsGitignore: true),
            FileIndexOptions(includeHidden: true, respectsGitignore: false),
        ])
        #expect(fixture.indexFactoryCalls.withLock { $0 }.count == 1) // One index per workspace.
    }

    @Test func rebuildFailureShowsInTheBanner() async {
        let fixture = WorkspaceFixture()
        await prepare(fixture)
        await fixture.fileIndex.failRebuilds(with: .fileSystem(.notFound(URL(filePath: "/project"))))
        let workspace = fixture.makeWorkspace(project: root)
        let task = await started(workspace)
        defer { task.cancel() }
        #expect(await Poll.until { workspace.errorMessage != nil })
        #expect(!workspace.fileIndex.isReady)
    }

    @Test func findUsesGitGrepInARepositoryAndTheWalkOtherwise() async throws {
        let repository = WorkspaceFixture(gitResult: .success(GitStatusFactory.status(root: root)))
        await prepare(repository)
        let inRepository = repository.makeWorkspace(project: root)
        let first = await started(inRepository)
        defer { first.cancel() }
        #expect(await Poll.until { inRepository.tree.isGitignoreAvailable })
        let gitSearcher = try #require(repository.gitSearcher as? FakeContentSearcher)
        inRepository.findInFiles.query = "x"
        await inRepository.findInFiles.searchNow().value
        #expect(await gitSearcher.queries.count == 1)
        #expect(await repository.folderSearcher.queries.isEmpty)

        let folder = WorkspaceFixture(gitResult: .failure(.notARepository))
        await prepare(folder)
        let plain = folder.makeWorkspace(project: root)
        let second = await started(plain)
        defer { second.cancel() }
        #expect(await Poll.until { plain.git.state == .notARepository })
        plain.findInFiles.query = "x"
        await plain.findInFiles.searchNow().value
        #expect(await folder.folderSearcher.queries.count == 1)
        #expect(await folder.folderSearcher.roots == [root])
    }

    @Test func findScopeFollowsTheTreeToggles() async {
        let fixture = WorkspaceFixture()
        let workspace = fixture.makeWorkspace(project: root)
        #expect(workspace.findInFiles.currentQuery.includeHidden == false)
        #expect(workspace.findInFiles.currentQuery.includeIgnored == false)
        await workspace.tree.setShowHiddenFiles(true)
        await workspace.tree.setRespectGitignore(false)
        #expect(workspace.findInFiles.currentQuery.includeHidden)
        #expect(workspace.findInFiles.currentQuery.includeIgnored)
    }

    /// A Find click reaches `open(url:line:column:length:)` with characters, not UTF-16 units: the file opens in a
    /// tab with the match selected.
    @Test func findClickOpensTheFileAtTheConvertedLocation() async throws {
        let fixture = WorkspaceFixture()
        let file = root.appending(path: "src/a.swift", directoryHint: .notDirectory)
        fixture.textFiles.setText("// 👍🏽é\nlet 👍🏽 = \"foo\"\n", at: file, fingerprint: FakeTextFileService.fingerprint(1))
        let workspace = fixture.makeWorkspace(project: root)
        let recorded = CallRecorder<[Int]>()
        let open = workspace.findInFiles.onOpen
        workspace.findInFiles.onOpen = { url, line, column, length in
            recorded.record([line, column, length])
            open?(url, line, column, length)
        }
        let line = "let 👍🏽 = \"foo\""
        workspace.findInFiles.open(ContentSearchMatch(
            relativePath: "src/a.swift", line: 2, column: 13, lineText: line, matchRanges: [12 ..< 15]
        ))
        #expect(recorded.values == [[2, 10, 3]])
        #expect(await Poll.until { workspace.editorTabs.activeTab?.url == file })
        await workspace.lastSelectTask?.value
        #expect(await Poll.until { workspace.editorTabs.activeEditor?.document != nil })
        // The open-at-location task runs after the select; let it apply the selection request.
        try await Task.sleep(for: .milliseconds(50))
        #expect(shownSelection(of: workspace.editorTabs.activeTab) == "foo")
        #expect(workspace.selection == file)
    }

    /// The selected text of `tab`'s editor once hosted in a window (the requested selection is applied on attach);
    /// `nil` before the tab has a document.
    private func shownSelection(of tab: EditorTab?) -> String? {
        guard let editor = tab?.editor, let document = editor.document,
              let hosted = HostedEditor(document: document, editor: editor)
        else { return nil }
        defer { hosted.close() }
        return (hosted.textView.string as NSString).substring(with: hosted.textView.selectedRange())
    }

    @Test func quickOpenFileOpensLikeATreeClickAndFolderRevealsInTheTree() async {
        let fixture = WorkspaceFixture()
        await prepare(fixture)
        let src = root.appending(path: "src", directoryHint: .isDirectory)
        await fixture.lister.setChildren([FileNodeFactory.folder("deep", in: src)], of: src)
        let readme = root.appending(path: "README.md", directoryHint: .notDirectory)
        fixture.textFiles.setText("# Hi\n", at: readme, fingerprint: FakeTextFileService.fingerprint(1))
        let workspace = fixture.makeWorkspace(project: root)
        let task = await started(workspace)
        defer { task.cancel() }

        workspace.quickOpen.onOpenFile?(readme)
        #expect(await Poll.until { workspace.editorTabs.activeTab?.url == readme })
        #expect(workspace.selection == readme)

        workspace.sidebarTab = .changes
        let deep = src.appending(path: "deep", directoryHint: .isDirectory)
        workspace.quickOpen.onRevealFolder?(deep)
        #expect(await Poll.until { workspace.selection == deep })
        #expect(workspace.sidebarTab == .files)
        #expect(workspace.tree.isExpanded(src))
        #expect(workspace.tree.rows.contains { $0.node.url == deep })
    }

    /// AUDIT3 SE-focus: a file opened from Quick Open or Search Everywhere takes the keyboard (the card's focus
    /// restore had handed it back to the terminal).
    @Test func quickOpenAndSearchEverywhereGiveTheOpenedEditorTheKeyboard() async throws {
        let fixture = WorkspaceFixture()
        await prepare(fixture)
        let readme = root.appending(path: "README.md", directoryHint: .notDirectory)
        let notes = root.appending(path: "notes.txt", directoryHint: .notDirectory)
        fixture.textFiles.setText("# Hi\n", at: readme, fingerprint: FakeTextFileService.fingerprint(1))
        fixture.textFiles.setText("a\nb\nc\n", at: notes, fingerprint: FakeTextFileService.fingerprint(2))
        let workspace = fixture.makeWorkspace(project: root)
        let task = await started(workspace)
        defer { task.cancel() }

        workspace.quickOpen.onOpenFile?(readme)
        #expect(await Poll.until { workspace.editorTabs.activeEditor?.document?.buffer.isFocusRequested == true })
        #expect(workspace.editorTabs.activeTab?.url == readme)

        let target = try #require(LineColumnQuery("3"))
        workspace.searchEverywhere.onOpenFileAtLine?(notes, target)
        #expect(await Poll.until {
            workspace.editorTabs.activeTab?.url == notes
                && workspace.editorTabs.activeEditor?.document?.buffer.isFocusRequested == true
        })
    }

    @Test func quickOpenEmptyQueryListsTheOpenTabs() async {
        let fixture = WorkspaceFixture()
        let a = root.appending(path: "a.swift", directoryHint: .notDirectory)
        let b = root.appending(path: "src/b.swift", directoryHint: .notDirectory)
        fixture.textFiles.setText("a\n", at: a, fingerprint: FakeTextFileService.fingerprint(1))
        fixture.textFiles.setText("b\n", at: b, fingerprint: FakeTextFileService.fingerprint(2))
        let workspace = fixture.makeWorkspace(project: root)
        await workspace.editorTabs.open(a, mode: .permanent)
        await workspace.editorTabs.open(b, mode: .permanent)
        workspace.quickOpen.present()
        #expect(workspace.quickOpen.rows.map(\.relativePath) == ["a.swift", "src/b.swift"])
        #expect(workspace.quickOpen.rows.flatMap(\.nameHighlights).isEmpty)
    }

    @Test func findInFilesCommandOpensThePopupAndRequestsFocus() {
        let workspace = WorkspaceFixture().makeWorkspace(project: root)
        let before = workspace.findPopup.focusRequest
        workspace.showFindInFiles()
        #expect(workspace.findPopup.isPresented)
        #expect(workspace.findPopup.focusRequest == before + 1)
        #expect(workspace.findPopup.find === workspace.findInFiles, "the popup edits the window's search")
    }
}
