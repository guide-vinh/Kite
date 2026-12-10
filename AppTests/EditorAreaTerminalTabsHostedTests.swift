import AppKit
import CoreKit
@testable import Kite
import SwiftUI
import Testing

/// CROSSMODE F7, F10 (report 2026-12-05-crossmode) in the real project window, terminals shown as tabs (fakes
/// only; no shell starts; keys and clicks go through the window, the test app is never active):
/// - F7: New AI Session's "invalid command" notice shows while a file tab is active;
/// - F10: ⌘\ on a terminal tab moves it to the right pane, which keeps the pane focus and the keyboard, so the next
///   ⌘T opens there.
@MainActor
@Suite(.serialized)
struct EditorAreaTerminalTabsHostedTests {
    /// A terminal view that takes the keyboard.
    private final class TerminalStandIn: NSView {
        override var acceptsFirstResponder: Bool {
            true
        }
    }

    private struct Hosted {
        let shot: BranchSnapshotWindow
        let terminals: [TerminalStandIn]

        var workspace: WorkspaceViewModel {
            shot.workspace
        }

        var window: NSWindow {
            shot.window
        }
    }

    /// The window with `count` terminals shown as tabs and project.yml open; terminal `active` is the active tab, with
    /// the keyboard.
    private func hosted(active: Int = 0, count: Int = 2) async throws -> Hosted {
        let terminals = (0 ..< count).map { _ in TerminalStandIn() }
        var options = BranchSnapshotWindow.Options()
        options.sessions = terminals.enumerated().map { index, view in
            FakeTerminalSession(title: "zsh-\(index)", view: view)
        }
        let shot = try #require(await BranchSnapshotWindow(options))
        shot.window.makeKeyAndOrderFront(nil)
        await SnapshotSessions.openTabs(terminals.count, in: shot.workspace.terminal)
        await shot.workspace.showTerminalsAsTabs().value
        shot.project.fixture.textFiles.setText(
            "name: Kite\n", at: SnapshotProject.selectedFile, fingerprint: FakeTextFileService.fingerprint(1)
        )
        await shot.workspace.editorTabs.open(SnapshotProject.selectedFile, mode: .permanent)
        let terminal = try #require(shot.workspace.terminal.tabs.dropFirst(active).first)
        let strip = try #require(shot.workspace.editorTabs.tab(forTerminal: terminal.id))
        await shot.workspace.editorTabs.selectFromStrip(strip.id)
        #expect(await Poll.until { shot.window.firstResponder === terminals[active] }, "the terminal has the keyboard")
        try await Task.sleep(for: SnapshotRenderer.settleTime)
        return Hosted(shot: shot, terminals: terminals)
    }

    @Test func theInvalidCommandNoticeShowsOverAFileTab() async throws {
        let hosted = try await hosted()
        defer { Task { await hosted.shot.close() } }
        await hosted.workspace.editorTabs.open(SnapshotProject.selectedFile, mode: .permanent)
        #expect(hosted.workspace.editorTabs.activeTab?.terminal == nil, "a file tab is active")
        hosted.shot.project.fixture.store.set("claude\tx", for: AppSettings.aiSessionCommand)

        await hosted.workspace.terminal.startAISession(agent: .custom)
        let message = AISessionCommandError.containsControlCharacter.message(locale: Locale(identifier: "en"))
        LayoutElementCollector.enableAccessibility()
        let shown = await Poll.until {
            LayoutElementCollector.collect(in: hosted.window).elements.contains { $0.label.contains(message) }
        }
        #expect(shown, "the notice is in the window")
    }

    /// The moved terminal's neighbour, shown in the left pane, is a terminal too (CROSSMODE b2: "slow" next to "zsh").
    /// ⌘\ and a drop on the editor area's right edge.
    /// Hosted only (TESTFOCUS3): the keyboard after the move is the key window's first responder; with the test host in
    /// the background on the person's Mac it failed twice in local gates (dbb77249, 0df6e3f1), never on the runner.
    @Test(.hostedOnly, arguments: [false, true])
    func aTerminalMovedToTheRightPaneKeepsThePaneFocusAndTheKeyboard(byDrop: Bool) async throws {
        HostedOnly.activateHost()
        let hosted = try await hosted(active: 1, count: 3) // Strip: zsh-0, project.yml, zsh-1, zsh-2.
        defer { Task { await hosted.shot.close() } }
        let moved = try #require(hosted.workspace.terminal.tabs.dropFirst().first)
        let movedStrip = try #require(hosted.workspace.editorTabs.tab(forTerminal: moved.id))

        if byDrop {
            await hosted.workspace.drop(.editorTab(movedStrip.id), atEdge: .secondary)?.value
        } else {
            await hosted.workspace.splitActiveEditorTab()?.value
        }
        try await Task.sleep(for: SnapshotRenderer.settleTime)
        let tabs = hosted.workspace.editorTabs
        #expect(tabs.isSplit)
        #expect(tabs.activeTab(in: .primary)?.terminal != nil, "the left pane shows the other terminal")
        #expect(tabs.panes.focusedPane == .secondary, "the right pane has the focus")
        #expect(tabs.activeTab?.terminal?.id == moved.id)
        #expect(hosted.window.firstResponder === hosted.terminals[1], "and the moved terminal the keyboard")

        hosted.workspace.terminal.newTab() // ⌘T
        await hosted.workspace.terminal.pendingNewTab?.value
        let opened = try #require(hosted.workspace.terminal.tabs.last)
        #expect(await Poll.until { tabs.tab(forTerminal: opened.id) != nil })
        let strip = try #require(tabs.tab(forTerminal: opened.id))
        #expect(tabs.panes.pane(of: strip.id) == .secondary, "⌘T opens in the right pane")
    }
}
