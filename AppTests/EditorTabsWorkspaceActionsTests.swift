import AppKit
import CoreKit
import EditorKit
import Foundation
@testable import Kite
import Testing

/// Workspace entry points of round B: double click from the tree / Changes list (permanent tab), opening a file at a
/// line and column (search results), and the editor tab menu's actions. Preview tab claims run with Settings ›
/// General › "Use preview tab" on; claims that hold either way run with both values.
@MainActor
struct EditorTabsWorkspaceActionsTests {
    private let root = URL(filePath: "/project", directoryHint: .isDirectory)
    private let first = EditorFixture.file
    private let second = EditorFixture.other
    private static let lines = (1 ... 300).map { "let value\($0) = \($0)" }.joined(separator: "\n") + "\n"

    private func workspace(usesPreviewTab: Bool = false) -> (WorkspaceFixture, WorkspaceViewModel) {
        let fixture = WorkspaceFixture()
        fixture.store.set(usesPreviewTab, for: AppSettings.editorUsesPreviewTab)
        fixture.textFiles.setText(Self.lines, at: first, fingerprint: FakeTextFileService.fingerprint(1))
        fixture.textFiles.setText("two\nlines\n", at: second, fingerprint: FakeTextFileService.fingerprint(2))
        return (fixture, fixture.makeWorkspace(project: root))
    }

    /// The text selected in `tab`'s editor once it is on screen (hosted like the main area shows it).
    private func shownSelection(of tab: EditorTab?) throws -> String {
        let editor = try #require(tab?.editor)
        let document = try #require(editor.document)
        let hosted = try #require(HostedEditor(document: document, editor: editor))
        defer { hosted.close() }
        return (hosted.textView.string as NSString).substring(with: hosted.textView.selectedRange())
    }

    // MARK: Double click

    /// The first click selects (preview tab when that setting is on), the double click pins that same tab: one tab,
    /// one load.
    @Test(arguments: [false, true])
    func doubleClickPinsThePreviewOpenedByItsFirstClick(usesPreviewTab: Bool) async {
        let (fixture, workspace) = workspace(usesPreviewTab: usesPreviewTab)
        workspace.select(first)
        await workspace.openPermanently(first).value
        #expect(workspace.editorTabs.tabs.map(\.url) == [first])
        #expect(workspace.editorTabs.activeTab?.isPreview == false)
        #expect(fixture.textFiles.loads == [first])
        #expect(workspace.selection == first)
    }

    /// A double-clicked file is not replaced by the next single click (which opens the preview tab when that setting
    /// is on, a permanent tab otherwise).
    @Test(arguments: [false, true])
    func doubleClickedFileStaysOpenWhenAnotherFileIsSelected(usesPreviewTab: Bool) async {
        let (_, workspace) = workspace(usesPreviewTab: usesPreviewTab)
        workspace.select(first)
        await workspace.openPermanently(first).value
        await workspace.select(second).value
        #expect(workspace.editorTabs.tabs.map(\.url) == [first, second])
        #expect(workspace.editorTabs.tabs.map(\.isPreview) == [false, usesPreviewTab])
    }

    /// Changes rows use the same path with the row's URL (repository root + path), here outside the project folder.
    @Test func doubleClickOnAChangesRowOpensItsFilePermanently() async {
        let fixture = WorkspaceFixture()
        let repositoryFile = URL(filePath: "/repo/README.md")
        fixture.textFiles.setText("readme\n", at: repositoryFile, fingerprint: FakeTextFileService.fingerprint(3))
        let workspace = fixture.makeWorkspace(project: root)
        workspace.select(repositoryFile)
        await workspace.openPermanently(repositoryFile).value
        #expect(workspace.editorTabs.tabs.map(\.url) == [repositoryFile])
        #expect(workspace.editorTabs.activeTab?.isPreview == false)
    }

    // MARK: Open at a position

    /// In the preview tab with that setting on, in a permanent tab by default.
    @Test(arguments: [false, true])
    func openingAnUnopenedFileAtALineSelectsTheRangeInANewTab(usesPreviewTab: Bool) async throws {
        let (_, workspace) = workspace(usesPreviewTab: usesPreviewTab)
        await workspace.open(url: first, line: 250, column: 5, length: 8).value
        #expect(workspace.editorTabs.tabs.count == 1)
        #expect(workspace.editorTabs.activeTab?.isPreview == usesPreviewTab)
        #expect(workspace.selection == first)
        #expect(try shownSelection(of: workspace.editorTabs.activeTab) == "value250")
    }

    @Test func openingAnOpenFileAtALineActivatesItsTabWithoutReloading() async throws {
        let (fixture, workspace) = workspace()
        await workspace.editorTabs.open(first, mode: .permanent)
        await workspace.select(second).value
        let loads = fixture.textFiles.loads.count
        await workspace.open(url: first, line: 2, column: 1, length: 3).value
        #expect(workspace.editorTabs.activeTab?.url == first)
        #expect(workspace.editorTabs.tabs.count == 2)
        #expect(fixture.textFiles.loads.count == loads)
        #expect(try shownSelection(of: workspace.editorTabs.activeTab) == "let")
    }

    @Test func openingARestoredTabNotLoadedYetLoadsItThenSelects() async throws {
        let (fixture, workspace) = workspace()
        let record = EditorTabsRecord(
            project: root,
            tabs: [EditorTabRecord(url: first, isPreview: false), EditorTabRecord(url: second, isPreview: false)],
            activeIndex: 1
        )
        fixture.store.set([record], for: AppSettings.editorOpenTabs)
        await workspace.editorTabs.restore()
        #expect(workspace.editorTabs.tab(for: first)?.isLoaded == false)

        await workspace.open(url: first, line: 300, column: 16, length: 3).value

        #expect(workspace.editorTabs.tabs.count == 2)
        #expect(workspace.editorTabs.activeTab?.url == first)
        #expect(try shownSelection(of: workspace.editorTabs.activeTab) == "300")
    }

    @Test func positionsAreClampedToTheFile() async throws {
        let (_, workspace) = workspace()
        await workspace.open(url: second, line: 99, column: 99, length: 5).value
        #expect(try shownSelection(of: workspace.editorTabs.activeTab) == "", "a caret at the end, nothing selected")
    }

    // MARK: Tab menu

    @Test func tabMenuActionsUseTheFileAdapters() async throws {
        let (fixture, workspace) = workspace()
        await workspace.editorTabs.open(first, mode: .permanent)
        let tab = try #require(workspace.editorTabs.activeTab)
        let menu = workspace.editorTabMenu(for: tab)
        await workspace.perform(.revealInFinder, from: menu).value
        await workspace.perform(.copyPath, from: menu).value
        await workspace.perform(.copyRelativePath, from: menu).value
        #expect(fixture.revealer.revealed == [first])
        #expect(fixture.pasteboard.written == ["/project/src/main.swift", "src/main.swift"])
    }

    @Test func tabMenuClosesAndKeepsOpen() async throws {
        let (_, workspace) = workspace(usesPreviewTab: true)
        await workspace.editorTabs.open(first, mode: .permanent)
        await workspace.select(second).value
        let preview = try #require(workspace.editorTabs.activeTab)
        #expect(preview.isPreview)
        await workspace.perform(.keepOpen, from: workspace.editorTabMenu(for: preview)).value
        #expect(!preview.isPreview, "Keep Open (also the tab's double click) pins the preview")

        await workspace.perform(.closeOthers, from: workspace.editorTabMenu(for: preview)).value
        #expect(workspace.editorTabs.tabs.map(\.url) == [second])
        await workspace.perform(.close, from: workspace.editorTabMenu(for: preview)).value
        #expect(workspace.editorTabs.tabs.isEmpty)
    }

    @Test func disabledActionDoesNothing() async throws {
        let (_, workspace) = workspace()
        await workspace.editorTabs.open(first, mode: .permanent)
        let tab = try #require(workspace.editorTabs.activeTab)
        let menu = workspace.editorTabMenu(for: tab)
        #expect(!menu.isEnabled(.closeTabsToTheRight))
        await workspace.perform(.keepOpen, from: menu).value // Not in a permanent tab's menu.
        await workspace.perform(.closeOthers, from: menu).value
        #expect(workspace.editorTabs.tabs.count == 1)
    }

    @Test func revealInFileTreeShowsTheFilesTabAndSelectsTheFile() async throws {
        let (_, workspace) = workspace()
        await workspace.editorTabs.open(first, mode: .permanent)
        await workspace.select(nil).value
        workspace.sidebarTab = .changes
        let tab = try #require(workspace.editorTabs.activeTab)
        await workspace.perform(.revealInFileTree, from: workspace.editorTabMenu(for: tab)).value
        #expect(workspace.sidebarTab == .files)
        #expect(workspace.selection == first)
        #expect(workspace.editorTabs.tabs.count == 1, "the open tab is activated, not opened again")
    }
}
