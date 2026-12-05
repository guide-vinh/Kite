import CoreKit
import Foundation
@testable import Kite
import Testing

/// CROSSMODE hidden containers (ADR 2026-12-05 reveal-the-host-container), at the workspace: Maximize Terminal in Tabs
/// layout with a file tab active (F6), a bell in an editor-area terminal under Maximize Terminal (F11), and a file
/// opened while the editor area is maximized (F12). Only workspace entry points, so the same tests run on the build
/// without the fix (the control).
@MainActor
struct HiddenContainerWorkspaceTests {
    private static let project = URL(filePath: "/projects/alpha", directoryHint: .isDirectory)
    private let file = EditorFixture.file

    /// A workspace with `count` panel terminals open and `file` readable.
    private func launch(_ fixture: WorkspaceFixture, tabs count: Int) async -> WorkspaceViewModel {
        fixture.textFiles.setText("let a = 1\n", at: file, fingerprint: FakeTextFileService.fingerprint(1))
        let workspace = fixture.makeWorkspace(project: Self.project)
        await workspace.environmentLoader.load()
        await workspace.terminal.activate()
        while workspace.terminal.tabs.count < count {
            workspace.terminal.newTab()
            await workspace.terminal.pendingNewTab?.value
        }
        return workspace
    }

    @Test func maximizeTerminalInTabsLayoutWithAFileActiveMaximizesTheEditorAreaOverItsTerminal() async throws {
        let fixture = WorkspaceFixture()
        let workspace = await launch(fixture, tabs: 1)
        defer { workspace.close() }
        let id = try #require(workspace.terminal.tabs.first).id
        await workspace.showTerminalsAsTabs().value
        await workspace.select(file).value
        #expect(workspace.editorTabs.activeTab?.terminal == nil, "a file tab is active")

        workspace.toggleMaximizeForActingTerminal()
        #expect(await Poll.until { workspace.toolWindows.isMaximized })
        #expect(!workspace.toolWindows.isTerminalMaximized, "never the panel Tabs layout hides (F6)")
        #expect(workspace.toolWindows.isEditorMaximized)
        #expect(await Poll.until { workspace.editorTabs.activeTab?.terminal?.id == id }, "over its terminal")

        workspace.toggleMaximizeForActingTerminal()
        #expect(await Poll.until { !workspace.toolWindows.isMaximized })
    }

    @Test func aFileOpenedWhileTheEditorAreaIsMaximizedOpensInIt() async {
        let fixture = WorkspaceFixture()
        let workspace = await launch(fixture, tabs: 1)
        defer { workspace.close() }
        await workspace.showTerminalsAsTabs().value
        workspace.toggleEditorMaximized()
        #expect(await Poll.until { workspace.toolWindows.isEditorMaximized })

        await workspace.openSearchResult(file).value
        #expect(workspace.editorTabs.activeTab?.url == file)
        #expect(workspace.toolWindows.isEditorMaximized, "still maximized (F12)")
        #expect(!workspace.toolWindows.isSidebarVisible, "the sidebar stays hidden")
        await workspace.open(url: file, line: 1, column: 1).value
        #expect(workspace.toolWindows.isEditorMaximized)
    }

    @Test func aFileOpenedUnderMaximizeTerminalStillRestoresTheLayout() async {
        let fixture = WorkspaceFixture()
        let workspace = await launch(fixture, tabs: 1)
        defer { workspace.close() }
        workspace.toggleTerminalMaximized()
        #expect(await Poll.until { workspace.toolWindows.isTerminalMaximized })

        await workspace.select(file).value
        #expect(!workspace.toolWindows.isMaximized, "the editor area comes back to show the file")
    }

    @Test func anEditorAreaTerminalUnderMaximizeTerminalIsNotInView() async throws {
        let fixture = WorkspaceFixture()
        let workspace = await launch(fixture, tabs: 2)
        defer { workspace.close() }
        let moved = try #require(workspace.terminal.tabs.first).id
        let panel = try #require(workspace.terminal.tabs.last).id
        await workspace.moveTerminalToEditorArea(moved)?.value
        workspace.terminal.select(id: panel)
        #expect(await Poll.until { workspace.terminal.editorAreaActiveTabID == moved })
        #expect(workspace.terminal.bellVisibility(of: moved) == .inView)

        workspace.toggleTerminalMaximized()
        #expect(await Poll.until { workspace.toolWindows.isTerminalMaximized })
        #expect(workspace.terminal.bellVisibility(of: moved) == .hidden, "Maximize Terminal hides it (F11)")
        #expect(workspace.terminal.bellVisibility(of: panel) == .inView)

        workspace.toggleTerminalMaximized()
        #expect(await Poll.until { !workspace.toolWindows.isMaximized })
        #expect(workspace.terminal.bellVisibility(of: moved) == .inView)
    }
}
