import Foundation
@testable import Kite
import Testing

/// CROSSMODE F8 (ADR 2026-12-05 reveal-the-host-container): ⌃⌘C on a tab whose container is hidden (the panel closed,
/// a pane maximized) brings that container on screen with the Chat open; it never toggles the Chat out of sight.
@MainActor
struct ChatToggleHiddenHostTests {
    /// What the workspace would answer and do (`isHostShown`, `revealHost`).
    @MainActor
    private final class Host {
        var shown = false
        var revealed: [UUID] = []
    }

    @Test func toggleChatRevealsAHiddenHostAndOpens() async {
        let fixture = await TerminalChatFixture()
        let chat = fixture.chat
        fixture.terminal.select(id: fixture.claudeTab)
        let host = Host()
        chat.isHostShown = { _ in host.shown }
        chat.revealHost = { id in host.revealed.append(id) }

        chat.toggleActing()
        #expect(host.revealed == [fixture.claudeTab])
        #expect(chat.isOpen(fixture.claudeTab))

        chat.toggleActing()
        #expect(host.revealed.count == 2, "still hidden: revealed again")
        #expect(chat.isOpen(fixture.claudeTab), "and left open, not closed out of sight")

        host.shown = true
        chat.toggleActing()
        #expect(!chat.isOpen(fixture.claudeTab), "shown: the key toggles as before")
        #expect(host.revealed.count == 2)
        chat.closeAll()
    }

    @Test func theWorkspaceKnowsWhetherATerminalsHostIsShown() async throws {
        let fixture = WorkspaceFixture()
        let workspace = fixture.makeWorkspace(project: URL(filePath: "/projects/alpha", directoryHint: .isDirectory))
        defer { workspace.close() }
        await workspace.environmentLoader.load()
        await workspace.terminal.activate()
        let id = try #require(workspace.terminal.tabs.first).id
        workspace.toolWindows.show(.terminal)
        #expect(workspace.isHostShown(ofTerminal: id))

        workspace.toolWindows.hide(.terminal)
        #expect(!workspace.isHostShown(ofTerminal: id), "the panel is closed")
        #expect(workspace.reveal(.terminalPanel))
        #expect(workspace.toolWindows.isTerminalVisible)

        await workspace.showTerminalsAsTabs().value
        #expect(workspace.host(ofTerminal: id) == .editorArea, "Tabs layout: hosted by the editor area")
        #expect(workspace.isHostShown(ofTerminal: id))
        #expect(!workspace.reveal(.terminalPanel), "the panel cannot show in Tabs layout")
    }
}
