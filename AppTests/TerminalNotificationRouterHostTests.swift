import CoreKit
import Foundation
@testable import Kite
import Testing

/// CROSSMODE F13 (ADR 2026-12-05 reveal-the-host-container): a notification or sessions-board click on a terminal that
/// lives in the editor area shows it there; it never forces the Terminal tool window open (written app-wide) nor
/// undoes the editor area's maximize.
@MainActor
struct TerminalNotificationRouterHostTests {
    private let meadow = ProjectWindowsFixture.meadow

    @Test func aClickOnAnEditorAreaTerminalShowsItWhereItIs() async throws {
        let fixture = ProjectWindowsFixture(sessions: [FakeTerminalSession(), FakeTerminalSession()])
        defer { fixture.close() }
        _ = fixture.window([meadow])
        await fixture.startTerminal(meadow)
        let workspace = try #require(fixture.workspace(meadow))
        workspace.terminal.newTab()
        await workspace.terminal.pendingNewTab?.value
        let target = try #require(workspace.terminal.tabs.first).id
        await workspace.showTerminalsAsTabs().value
        try await workspace.editorTabs.selectFromStrip(#require(workspace.editorTabs.tab(forTerminal: target)).id)
        workspace.toggleEditorMaximized()
        #expect(await Poll.until { workspace.toolWindows.isEditorMaximized })
        let other = try #require(workspace.terminal.tabs.last).id
        try await workspace.editorTabs.selectFromStrip(#require(workspace.editorTabs.tab(forTerminal: other)).id)
        fixture.store.set(false, for: AppSettings.terminalVisible)
        let router = TerminalNotificationRouter(
            windows: fixture.windows, workspaces: fixture.workspaces, bringForward: { _ in }, activateApp: {}
        )

        router.open(TerminalNotificationTarget(project: meadow, tab: target))
        #expect(await Poll.until { workspace.editorTabs.activeTab?.terminal?.id == target }, "shown in the strip")
        #expect(workspace.toolWindows.isEditorMaximized, "the maximize stays")
        #expect(!workspace.toolWindows.isSidebarVisible)
        #expect(fixture.store.value(for: AppSettings.terminalVisible) == false, "nothing written app-wide")
    }
}
