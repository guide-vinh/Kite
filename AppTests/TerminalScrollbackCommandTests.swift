import CoreKit
import Foundation
@testable import Kite
import Testing

/// The focused terminal's scrollback keys in the App (KX-03), with fake sessions: what the menu items can do (no focus,
/// the alternate screen, the main screen), re-read after each chunk of output; each move reaches the focused tab's
/// session only; the help tags. The real views of both engines: `TerminalScrollbackHostedTests`.
@MainActor
struct TerminalScrollbackCommandTests {
    private static let project = URL(filePath: "/projects/alpha", directoryHint: .isDirectory)

    /// A workspace whose terminal has two tabs; the second is selected.
    private static func workspace(_ fixture: WorkspaceFixture) async -> WorkspaceViewModel {
        let workspace = fixture.makeWorkspace(project: project)
        await workspace.environmentLoader.load()
        await workspace.terminal.activate()
        workspace.terminal.openTab(workingDirectory: nil)
        return workspace
    }

    private static func session(_ workspace: WorkspaceViewModel, tab index: Int) throws -> FakeTerminalSession {
        try #require(workspace.terminal.tabs[index].session as? FakeTerminalSession)
    }

    @Test func availabilityFollowsFocusAndTheScreenAfterEachChunkOfOutput() async throws {
        let fixture = WorkspaceFixture()
        let workspace = await Self.workspace(fixture)
        defer { workspace.close() }
        let terminal = workspace.terminal
        let session = try Self.session(workspace, tab: 1)
        #expect(terminal.scrollbackAvailability == .noFocus)
        terminal.updateFocus(tabID: terminal.tabs[1].id, isFocused: true)
        #expect(terminal.scrollbackAvailability == .available, "a new shell shows its main screen")
        session.canMoveViewport = false
        #expect(terminal.scrollbackAvailability == .available, "read only after output")
        session.simulateAgentSignal(.attention(TerminalAgentMessage(title: nil, body: "done")))
        #expect(terminal.scrollbackAvailability == .available, "only a chunk of output re-reads it")
        session.simulateAgentSignal(.output)
        #expect(terminal.scrollbackAvailability == .alternateScreen)
        session.canMoveViewport = true
        session.simulateAgentSignal(.output)
        #expect(terminal.scrollbackAvailability == .available)
        terminal.updateFocus(tabID: terminal.tabs[1].id, isFocused: false)
        #expect(terminal.scrollbackAvailability == .noFocus)
    }

    @Test func theAgentStateStillGetsEverySignal() async throws {
        let fixture = WorkspaceFixture()
        let workspace = await Self.workspace(fixture)
        defer { workspace.close() }
        let session = try Self.session(workspace, tab: 0)
        session.simulateAgentSignal(.progress(.indeterminate))
        #expect(workspace.terminal.tabs[0].agentState == .working(progress: nil), "the chained agent state saw it")
    }

    @Test func anotherTabsScreenDoesNotChangeTheFocusedOne() async throws {
        let fixture = WorkspaceFixture()
        let workspace = await Self.workspace(fixture)
        defer { workspace.close() }
        let terminal = workspace.terminal
        terminal.updateFocus(tabID: terminal.tabs[1].id, isFocused: true)
        let other = try Self.session(workspace, tab: 0)
        other.canMoveViewport = false
        other.simulateAgentSignal(.output)
        #expect(terminal.scrollbackAvailability == .available)
        terminal.updateFocus(tabID: terminal.tabs[0].id, isFocused: true)
        #expect(terminal.scrollbackAvailability == .alternateScreen)
    }

    @Test func movesReachOnlyTheFocusedSession() async throws {
        let fixture = WorkspaceFixture()
        let workspace = await Self.workspace(fixture)
        defer { workspace.close() }
        let terminal = workspace.terminal
        let first = try Self.session(workspace, tab: 0)
        let second = try Self.session(workspace, tab: 1)
        #expect(!terminal.moveFocusedViewport(.pageUp), "no focused terminal: nothing happens")
        #expect(first.viewportMoves.isEmpty && second.viewportMoves.isEmpty)
        terminal.updateFocus(tabID: terminal.tabs[0].id, isFocused: true)
        for move in TerminalScrollbackMove.allCases {
            #expect(terminal.moveFocusedViewport(move), "\(move)")
        }
        #expect(first.viewportMoves == TerminalScrollbackMove.allCases)
        #expect(second.viewportMoves.isEmpty)
        first.canMoveViewport = false
        #expect(!terminal.moveFocusedViewport(.top), "the session's own answer")
    }

    @Test func helpTagsSayWhyTheItemsDoNothing() throws {
        let expected: [String: (focus: String, mainScreen: String)] = [
            "en": ("Click in a terminal first", "A full-screen program has no scrollback"),
            "vi": ("Hãy bấm vào một terminal trước", "Chương trình toàn màn hình không có lịch sử cuộn"),
        ]
        for (language, texts) in expected {
            let bundle = try LocalizationBundle.bundle(for: language)
            let locale = Locale(identifier: language)
            #expect(TerminalScrollbackAvailability.noFocus.reason(bundle: bundle, locale: locale) == texts.focus)
            #expect(TerminalScrollbackAvailability.alternateScreen.reason(bundle: bundle, locale: locale)
                == texts.mainScreen)
            #expect(TerminalScrollbackAvailability.available.reason(bundle: bundle, locale: locale) == nil)
        }
        #expect(TerminalScrollbackAvailability.available.isAvailable)
        #expect(!TerminalScrollbackAvailability.noFocus.isAvailable)
        #expect(!TerminalScrollbackAvailability.alternateScreen.isAvailable)
    }
}
