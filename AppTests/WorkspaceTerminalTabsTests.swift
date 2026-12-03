import CoreKit
import Foundation
@testable import Kite
import Testing

/// TERMTAB in the workspace: a move keeps the editor strip and the panel in step (the same session throughout),
/// closing the strip's terminal tab closes the terminal, a closed terminal leaves the strip, bulk closes and the
/// editor's record leave terminal tabs alone, and Show Next / Previous Tab counts a focused strip terminal.
@MainActor
struct WorkspaceTerminalTabsTests {
    private static let project = URL(filePath: "/projects/alpha", directoryHint: .isDirectory)
    private static let readme = project.appending(path: "README.md")

    private func workspace(_ fixture: WorkspaceFixture, tabs count: Int = 2) async -> WorkspaceViewModel {
        let workspace = fixture.makeWorkspace(project: Self.project)
        await workspace.environmentLoader.load()
        await workspace.terminal.activate()
        for _ in 1 ..< count {
            workspace.terminal.newTab()
        }
        return workspace
    }

    @Test func movingUpAddsAnActiveStripTabAndMovingBackRemovesIt() async throws {
        let fixture = WorkspaceFixture()
        let workspace = await workspace(fixture)
        defer { workspace.close() }
        let tab = try #require(workspace.terminal.tabs.first)
        let session = try #require(tab.session)

        await workspace.moveTerminalToEditorArea(tab.id)?.value
        let stripTab = try #require(workspace.editorTabs.tab(forTerminal: tab.id))
        #expect(workspace.editorTabs.activeTabID == stripTab.id)
        #expect(workspace.terminal.editorAreaActiveTabID == tab.id)
        #expect(!stripTab.isFile)
        #expect(stripTab.fileName == tab.displayTitle)
        #expect(workspace.selection == nil, "a terminal is no file: the tree keeps its selection")

        await workspace.moveTerminalToPanel(tab.id)?.value
        #expect(workspace.editorTabs.tabs.isEmpty)
        #expect(workspace.terminal.editorAreaActiveTabID == nil)
        #expect(workspace.terminal.selectedTabID == tab.id)
        #expect(workspace.toolWindows.isTerminalVisible)
        #expect(tab.session === session)
        #expect(fixture.sessionProvider.sessions.allSatisfy { $0.startCount == 1 && $0.terminateCount == 0 })
    }

    @Test func togglePlacementMovesEitherWay() async throws {
        let fixture = WorkspaceFixture()
        let workspace = await workspace(fixture)
        defer { workspace.close() }
        let tab = try #require(workspace.terminal.tabs.first)
        await workspace.toggleTerminalPlacement(tab.id)?.value
        #expect(tab.isInEditorArea)
        await workspace.toggleTerminalPlacement(tab.id)?.value
        #expect(!tab.isInEditorArea)
        #expect(workspace.editorTabs.tabs.isEmpty)
    }

    @Test func closingTheStripTabClosesItsTerminal() async throws {
        let fixture = WorkspaceFixture()
        let workspace = await workspace(fixture)
        defer { workspace.close() }
        let tab = try #require(workspace.terminal.tabs.first)
        await workspace.moveTerminalToEditorArea(tab.id)?.value
        let stripTab = try #require(workspace.editorTabs.tab(forTerminal: tab.id))

        #expect(await workspace.editorTabs.close(stripTab.id))
        #expect(!workspace.terminal.tabs.contains { $0.id == tab.id })
        #expect(await Poll.until { workspace.editorTabs.tabs.isEmpty })
    }

    @Test func aBusyStripTerminalAsksAndCancelKeepsIt() async throws {
        let fixture = WorkspaceFixture()
        let workspace = await workspace(fixture)
        defer { workspace.close() }
        let tab = try #require(workspace.terminal.tabs.first)
        await workspace.moveTerminalToEditorArea(tab.id)?.value
        let stripTab = try #require(workspace.editorTabs.tab(forTerminal: tab.id))
        let session = try #require(tab.session as? FakeTerminalSession)
        session.foregroundActivityResult = .running(processNames: ["vim"], includesClaude: false, includesCodex: false)

        let closing = Task { await workspace.editorTabs.close(stripTab.id) }
        #expect(await Poll.until { workspace.terminal.terminationPrompter.prompt != nil })
        workspace.terminal.terminationPrompter.answer(false)
        #expect(await closing.value == false)
        #expect(workspace.editorTabs.tab(forTerminal: tab.id) != nil)
        #expect(session.terminateCount == 0)
    }

    @Test func aTerminalClosedFromThePanelSideLeavesTheStrip() async throws {
        let fixture = WorkspaceFixture()
        let workspace = await workspace(fixture)
        defer { workspace.close() }
        let tab = try #require(workspace.terminal.tabs.first)
        await workspace.moveTerminalToEditorArea(tab.id)?.value
        workspace.terminal.closeTab(id: tab.id) // A shell exit with close-on-exit, ⌘W with its focus, …
        #expect(await Poll.until { workspace.editorTabs.tabs.isEmpty })
    }

    @Test func bulkClosesAndTheEditorRecordLeaveTerminalTabsAlone() async throws {
        let fixture = WorkspaceFixture()
        fixture.textFiles.setText("hello\n", at: Self.readme, fingerprint: FakeTextFileService.fingerprint(1))
        let workspace = await workspace(fixture)
        defer { workspace.close() }
        let tab = try #require(workspace.terminal.tabs.first)
        await workspace.editorTabs.open(Self.readme, mode: .permanent)
        await workspace.moveTerminalToEditorArea(tab.id)?.value
        let file = try #require(workspace.editorTabs.tab(for: Self.readme))

        await workspace.editorTabs.closeOthers(file.id)
        #expect(workspace.editorTabs.tab(forTerminal: tab.id) != nil)
        await workspace.editorTabs.closeTabsToTheRight(file.id)
        #expect(workspace.editorTabs.tab(forTerminal: tab.id) != nil)
        #expect(workspace.editorTabs.recentFiles == [Self.readme])

        let record = EditorTabsRecord.record(
            for: Self.project, in: fixture.store.value(for: AppSettings.editorOpenTabs)
        )
        #expect(record?.tabs.map(\.url) == [Self.readme])
        #expect(record?.activeIndex == 0, "the file used last is remembered as active")
    }

    @Test func showNextTabCountsAFocusedStripTerminal() async throws {
        let fixture = WorkspaceFixture()
        let workspace = await workspace(fixture)
        defer { workspace.close() }
        let tab = try #require(workspace.terminal.tabs.first)
        await workspace.moveTerminalToEditorArea(tab.id)?.value
        #expect(!workspace.editorTabs.isTerminalFocused(focusedTerminalID: workspace.terminal.focusedTabID))
        workspace.terminal.updateFocus(tabID: tab.id, isFocused: true)
        #expect(workspace.editorTabs.isTerminalFocused(focusedTerminalID: workspace.terminal.focusedTabID))
        #expect(!workspace.toolWindows.isTerminalFocused(), "the editor's, not the Terminal tool window's")
    }

    @Test func revealingAStripTerminalActivatesItsTab() async throws {
        let fixture = WorkspaceFixture()
        fixture.textFiles.setText("hello\n", at: Self.readme, fingerprint: FakeTextFileService.fingerprint(1))
        let workspace = await workspace(fixture)
        defer { workspace.close() }
        let tab = try #require(workspace.terminal.tabs.first)
        await workspace.moveTerminalToEditorArea(tab.id)?.value
        await workspace.editorTabs.open(Self.readme, mode: .permanent)
        #expect(workspace.terminal.editorAreaActiveTabID == nil)

        workspace.terminal.select(id: tab.id) // A notification's "show the tab".
        #expect(await Poll.until { workspace.editorTabs.activeTab?.terminal === tab })
        #expect(workspace.terminal.editorAreaActiveTabID == tab.id)
    }
}
