import CoreKit
import Foundation
@testable import Kite
import Testing

/// The Command History card (brief 49 Peer 2, FR-TERM-21) over a workspace with fake sessions and a fake history.
@MainActor
struct CommandHistoryViewModelTests {
    static let project = URL(filePath: "/projects/alpha", directoryHint: .isDirectory)
    static let start = Date(timeIntervalSinceReferenceDate: 800_000_000)

    /// Newest first, as the store returns them.
    static let entries = [
        entry("swift build", exit: 0, runs: 3),
        entry("git status", exit: 0, runs: 1),
        entry("make test", exit: 2, runs: 1),
        entry("git log --oneline", exit: 0, runs: 2),
    ]

    static func entry(_ command: String, exit: Int32?, runs: Int) -> CommandHistoryEntry {
        CommandHistoryEntry(command: command, lastRunAt: start, lastExitStatus: exit, runCount: runs)
    }

    /// A workspace with one open tab whose shell reports `status`, and `entries` saved.
    static func workspace(
        _ fixture: WorkspaceFixture,
        entries: [CommandHistoryEntry] = Self.entries,
        status: ShellIntegrationStatus = .active
    ) async throws -> (WorkspaceViewModel, FakeTerminalSession) {
        await fixture.commandHistory.setEntries(entries, for: project)
        let workspace = fixture.makeWorkspace(project: project)
        await workspace.environmentLoader.load()
        await workspace.terminal.activate()
        let session = try #require(workspace.terminal.selectedTab?.session as? FakeTerminalSession)
        session.simulateShellIntegrationStatus(status)
        return (workspace, session)
    }

    static func open(_ workspace: WorkspaceViewModel) async {
        workspace.showCommandHistory()
        await workspace.commandHistory.lastTask?.value
    }

    @Test func listsTheProjectsCommandsNewestFirst() async throws {
        let fixture = WorkspaceFixture()
        let (workspace, _) = try await Self.workspace(fixture)
        await Self.open(workspace)
        let history = workspace.commandHistory
        #expect(history.isPresented)
        #expect(history.rows.map(\.command) == Self.entries.map(\.command))
        #expect(history.selectedIndex == 0)
        #expect(history.message == nil)
        #expect(history.listNotice == nil)
        workspace.close()
    }

    @Test func everyWordMustOccurIgnoringCaseAndTheOrderStays() async throws {
        let fixture = WorkspaceFixture()
        let (workspace, _) = try await Self.workspace(fixture)
        await Self.open(workspace)
        let history = workspace.commandHistory
        history.query = "GIT"
        #expect(history.rows.map(\.command) == ["git status", "git log --oneline"])
        history.query = "git  one"
        #expect(history.rows.map(\.command) == ["git log --oneline"])
        history.query = "git build"
        #expect(history.rows.isEmpty)
        #expect(history.message == .noMatches)
        history.query = "   "
        #expect(history.rows.count == Self.entries.count)
        workspace.close()
    }

    @Test func returnPutsTheExactTextAtTheActiveTabsPromptAndFocusesIt() async throws {
        let fixture = WorkspaceFixture()
        let (workspace, session) = try await Self.workspace(fixture)
        await Self.open(workspace)
        let focusRequests = workspace.toolWindows.focusRequest(for: .terminal)
        workspace.commandHistory.moveSelection(by: 2)
        workspace.commandHistory.confirm()
        #expect(session.insertedTexts == ["make test"])
        #expect(!workspace.commandHistory.isPresented)
        #expect(workspace.toolWindows.focusRequest(for: .terminal) == focusRequests + 1)
        workspace.close()
    }

    @Test func aMultiLineCommandIsInsertedAsItIsWithoutANewlineAdded() async throws {
        let fixture = WorkspaceFixture()
        let text = "echo 'one\ntwo'"
        let (workspace, session) = try await Self.workspace(fixture, entries: [Self.entry(text, exit: 0, runs: 1)])
        await Self.open(workspace)
        workspace.commandHistory.confirm()
        #expect(session.insertedTexts == [text])
        #expect(session.insertedTexts.first?.hasSuffix("\n") == false)
        workspace.close()
    }

    @Test func withoutATabOneIsOpenedFirst() async throws {
        let fixture = WorkspaceFixture()
        let (workspace, first) = try await Self.workspace(fixture)
        workspace.terminal.closeSelectedTab()
        #expect(workspace.terminal.tabs.isEmpty)
        await Self.open(workspace)
        workspace.commandHistory.confirm()
        #expect(workspace.terminal.tabs.count == 1)
        let opened = try #require(workspace.terminal.selectedTab?.session as? FakeTerminalSession)
        #expect(opened !== first)
        #expect(opened.insertedTexts == ["swift build"])
        workspace.close()
    }

    @Test func escapeClosesAndInsertsNothing() async throws {
        let fixture = WorkspaceFixture()
        let (workspace, session) = try await Self.workspace(fixture)
        await Self.open(workspace)
        workspace.commandHistory.dismiss()
        #expect(!workspace.commandHistory.isPresented)
        #expect(session.insertedTexts.isEmpty)
        workspace.close()
    }

    @Test func commandDeleteForgetsTheSelectedCommand() async throws {
        let fixture = WorkspaceFixture()
        let (workspace, _) = try await Self.workspace(fixture)
        await Self.open(workspace)
        let history = workspace.commandHistory
        history.moveSelection(by: 1)
        #expect(history.deleteToBeginningOfLine())
        await history.lastTask?.value
        #expect(await fixture.commandHistory.removed == ["git status"])
        #expect(history.rows.map(\.command) == ["swift build", "make test", "git log --oneline"])
        #expect(history.selectedRow?.command == "make test")
        history.query = "nothing like it"
        #expect(!history.deleteToBeginningOfLine()) // No row: the field keeps ⌘⌫ for its text.
        workspace.close()
    }

    @Test func openingShowsTheHiddenTerminalAndKeepsAMaximizedOne() async throws {
        let fixture = WorkspaceFixture()
        let (workspace, _) = try await Self.workspace(fixture)
        workspace.toolWindows.hide(.terminal)
        #expect(!workspace.toolWindows.isVisible(.terminal))
        await Self.open(workspace)
        #expect(workspace.toolWindows.isVisible(.terminal))
        workspace.commandHistory.dismiss()
        workspace.toggleTerminalMaximized()
        #expect(workspace.toolWindows.isTerminalMaximized)
        await Self.open(workspace)
        #expect(workspace.toolWindows.isTerminalMaximized)
        workspace.close()
    }

    @Test func anotherCardClosesTheHistoryAndTheHistoryClosesOthers() async throws {
        let fixture = WorkspaceFixture()
        let (workspace, _) = try await Self.workspace(fixture)
        await Self.open(workspace)
        #expect(workspace.hasOpenCard)
        workspace.showSearchEverywhere(.all)
        #expect(!workspace.commandHistory.isPresented)
        await Self.open(workspace)
        #expect(!workspace.searchEverywhere.isPresented)
        #expect(workspace.commandHistory.isPresented)
        workspace.close()
    }
}
