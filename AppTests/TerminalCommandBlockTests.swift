import CoreKit
import Foundation
@testable import Kite
import Testing

/// The focused terminal's command blocks in the App (brief 49 Peer 4, FR-TERM-22/23/27): what the menu items can do
/// (no focus, focus without prompt marks, focus with them), and that each action reaches the focused tab's session —
/// never another tab's — with fake sessions.
@MainActor
struct TerminalCommandBlockTests {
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

    @Test func availabilityFollowsFocusAndShellIntegration() async throws {
        let fixture = WorkspaceFixture()
        let workspace = await Self.workspace(fixture)
        defer { workspace.close() }
        let terminal = workspace.terminal
        #expect(terminal.commandBlockAvailability == .noFocus)
        terminal.updateFocus(tabID: terminal.tabs[1].id, isFocused: true)
        #expect(terminal.commandBlockAvailability == .needsShellIntegration)
        try Self.session(workspace, tab: 1).simulateShellIntegrationStatus(.active)
        #expect(terminal.commandBlockAvailability == .available)
        try Self.session(workspace, tab: 1).simulateShellIntegrationStatus(.unsupportedShell("fish"))
        #expect(terminal.commandBlockAvailability == .needsShellIntegration)
        terminal.updateFocus(tabID: terminal.tabs[1].id, isFocused: false)
        #expect(terminal.commandBlockAvailability == .noFocus)
    }

    /// Fix round 2, S4: every status of the focused tab's fake session, as it changes, and focus moving between tabs.
    @Test func availabilityFollowsEveryStatusAndTheFocusedTab() async throws {
        let fixture = WorkspaceFixture()
        let workspace = await Self.workspace(fixture)
        defer { workspace.close() }
        let terminal = workspace.terminal
        let session = try Self.session(workspace, tab: 0)
        terminal.updateFocus(tabID: terminal.tabs[0].id, isFocused: true)
        let statuses: [(ShellIntegrationStatus, TerminalCommandBlockAvailability)] = [
            (.waiting, .needsShellIntegration), (.active, .available), (.off, .needsShellIntegration),
            (.unavailable(.cannotWrite(folder: Self.project)), .needsShellIntegration), (.active, .available),
        ]
        for (status, expected) in statuses {
            session.simulateShellIntegrationStatus(status)
            #expect(terminal.commandBlockAvailability == expected, "\(status)")
        }
        terminal.updateFocus(tabID: terminal.tabs[1].id, isFocused: true)
        #expect(terminal.commandBlockAvailability == .needsShellIntegration, "the other tab has no marks")
        terminal.updateFocus(tabID: terminal.tabs[0].id, isFocused: true)
        #expect(terminal.commandBlockAvailability == .available)
        terminal.updateFocus(tabID: terminal.tabs[0].id, isFocused: false)
        #expect(terminal.commandBlockAvailability == .noFocus)
    }

    @Test func anotherTabsStatusDoesNotEnableTheFocusedOne() async throws {
        let fixture = WorkspaceFixture()
        let workspace = await Self.workspace(fixture)
        defer { workspace.close() }
        workspace.terminal.updateFocus(tabID: workspace.terminal.tabs[1].id, isFocused: true)
        try Self.session(workspace, tab: 0).simulateShellIntegrationStatus(.active)
        #expect(workspace.terminal.commandBlockAvailability == .needsShellIntegration)
    }

    @Test func actionsReachOnlyTheFocusedSession() async throws {
        let fixture = WorkspaceFixture()
        let workspace = await Self.workspace(fixture)
        defer { workspace.close() }
        let terminal = workspace.terminal
        let first = try Self.session(workspace, tab: 0)
        let second = try Self.session(workspace, tab: 1)
        #expect(!terminal.jumpToPrompt(.previous), "no focused terminal: nothing happens")
        terminal.clearFocusedTerminal()
        #expect(first.jumps.isEmpty && second.jumps.isEmpty && second.clearCount == 0)
        terminal.updateFocus(tabID: terminal.tabs[0].id, isFocused: true)
        #expect(terminal.jumpToPrompt(.previous))
        #expect(terminal.jumpToPrompt(.next))
        terminal.clearFocusedTerminal()
        #expect(first.jumps == [.previous, .next])
        #expect(first.clearCount == 1)
        #expect(second.jumps.isEmpty && second.clearCount == 0)
    }

    @Test func copyLastOutputWritesTheFocusedOutputOnly() async throws {
        let fixture = WorkspaceFixture()
        let workspace = await Self.workspace(fixture)
        defer { workspace.close() }
        let session = try Self.session(workspace, tab: 1)
        workspace.terminal.updateFocus(tabID: workspace.terminal.tabs[1].id, isFocused: true)
        #expect(!workspace.copyLastTerminalOutput(), "no output yet")
        session.lastOutput = ""
        #expect(!workspace.copyLastTerminalOutput(), "an empty output leaves the pasteboard as it is")
        session.lastOutput = "a.txt\nb.txt"
        #expect(workspace.copyLastTerminalOutput())
        #expect(fixture.pasteboard.written == ["a.txt\nb.txt"])
        #expect(workspace.terminal.selectLastCommandOutput())
        #expect(session.selectOutputCount == 1)
    }

    @Test func helpTagsSayWhyAnItemDoesNothing() throws {
        for language in ["en", "vi"] {
            let bundle = try LocalizationBundle.bundle(for: language)
            let locale = Locale(identifier: language)
            let needs = TerminalCommandBlockAvailability.needsShellIntegration
            let reason = try #require(needs.reasonWithoutMarks(bundle: bundle, locale: locale))
            #expect(reason.contains("zsh"), "\(language)")
            #expect(needs.reasonWithoutFocus(bundle: bundle, locale: locale) == nil, "Clear needs only focus")
            let noFocus = try #require(
                TerminalCommandBlockAvailability.noFocus.reasonWithoutFocus(bundle: bundle, locale: locale)
            )
            #expect(!noFocus.isEmpty && noFocus != "terminal.menu.needsTerminalFocus", "\(language)")
            let available = TerminalCommandBlockAvailability.available
            #expect(available.reasonWithoutMarks(bundle: bundle, locale: locale) == nil)
        }
        let english = try LocalizationBundle.bundle(for: "en")
        #expect(TerminalCommandBlockAvailability.needsShellIntegration.reasonWithoutMarks(
            bundle: english, locale: Locale(identifier: "en")
        ) == "Needs shell integration (zsh)")
    }
}
