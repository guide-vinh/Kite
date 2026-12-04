import AppKit
import CoreKit
@testable import Kite
import SwiftUI
import Testing

/// Opt-in evidence (`KITE_SNAPSHOT_DIR`) for the public README's 0.1.8 features (brief README019), Kite Sky, Medium,
/// English, light and dark, `readme-<shot>-<light|dark>.png`:
/// - `chat`: the terminal panel (`TerminalPanelView`) with a Claude Code session in the invented project Lumen and its
///   Chat beside the terminal (layout B), scrolled to its end: the tool rows, the image the agent read, a code block
///   and the linked render shown inline (`ChatPaneSnapshotSample`), the terminal a real unstarted view showing the same session
///   (`ReadmeSnapshotSample.chatTerminalText`);
/// - `editor-terminal`: the Quillnote project window (`WebsiteSnapshotWindow`) with the diff of `NoteStore.swift` and
///   the third agent tab moved into the editor area's strip beside it, active, showing its test run; the panel keeps
///   the other two tabs.
/// Fakes and unstarted terminal views only; every text is invented.
@MainActor
@Suite(.tags(.rendering), .runsRendering)
struct ReadmeAgentViewsSnapshotTests {
    private typealias Sample = ReadmeSnapshotSample

    private static let chatWindowSize = NSSize(width: 1100, height: 620)
    private static let heroPanelHeight: Double = 400
    /// The agent tab moved into the editor area: "Search tests".
    private static let movedTab = 2
    /// Moves the cursor home and clears the screen before the moved tab's own transcript.
    private static let clearScreen = "\u{1B}[H\u{1B}[2J"

    @Test(.enabled(if: SnapshotRenderer.isEnabled)) func chat() async throws {
        let directory = try #require(try SnapshotRenderer.outputDirectory())
        let project = try ChatSnapshotSample.makeProject()
        defer { try? FileManager.default.removeItem(at: project) } // Test cleanup; a leftover harms nothing.
        for (name, appearance) in SnapshotRenderer.appearances {
            let screen = try TerminalPlacementSnapshotScreen(
                theme: .kiteSky, appearance: appearance, text: Sample.chatTerminalText
            )
            let sample = try await ChatPaneSnapshotSample(scene: .beside, project: project, firstView: screen.view)
            let view = TerminalPanelView(viewModel: sample.terminal, chat: sample.chat)
                .appTheme(TextSizeSnapshotTests.theme(.medium))
                .environment(\.locale, Locale(identifier: "en"))
                .environment(\.controlActiveState, .key)
            let window = SnapshotRenderer.window(with: view, appearance: appearance, size: Self.chatWindowSize)
            try await Task.sleep(for: SnapshotRenderer.settleTime)
            await sample.settle()
            #expect(sample.chat.chat(forTab: sample.terminal.tabs[0].id)?.state == .showing)
            screen.feed()
            try await SnapshotRenderer.render(
                window, name: "readme-chat", appearance: name, in: directory, terminalViews: [screen.view]
            )
            window.close()
            sample.close()
        }
    }

    @Test(.enabled(if: SnapshotRenderer.isEnabled)) func editorTerminal() async throws {
        let directory = try #require(try SnapshotRenderer.outputDirectory())
        for (name, appearance) in SnapshotRenderer.appearances {
            let output = SampleTerminalOutput()
            let sessions = output.sessions(titles: Sample.editorTabTitles)
            let icons = await ProjectIconRenderFixture.store(
                opaque: WebsiteSnapshotWindow.root, transparent: WebsiteSnapshotWindow.neighbours[1],
                others: WebsiteSnapshotWindow.neighbours
            )
            let window = try #require(await WebsiteSnapshotWindow(
                appearance: appearance, sessions: sessions, sidebarTab: .changes,
                bottomPanelHeight: Self.heroPanelHeight, size: BranchSnapshotWindow.windowSize, projectIcons: icons
            ))
            let workspace = window.workspace
            let terminal = workspace.terminal
            await SnapshotSessions.openTabs(sessions.count, in: terminal)
            terminal.claudeTabIDs = Set(Sample.claudeTabs.map { terminal.tabs[$0].id })
            terminal.codexTabIDs = [terminal.tabs[Sample.codexTab].id]
            terminal.select(id: terminal.tabs[0].id)
            sessions[Sample.codexTab].simulateAgentSignal(
                .attention(TerminalAgentMessage(title: nil, body: "Approve?"))
            )
            try await ReadmeSnapshotTests.openDiff(in: window)
            let moved = terminal.tabs[Self.movedTab]
            await workspace.moveTerminalToEditorArea(moved.id)?.value
            #expect(workspace.editorTabs.activeTab?.terminal === moved)
            #expect(terminal.panelTabs.count == Sample.editorTabTitles.count - 1)
            try await Task.sleep(for: SnapshotRenderer.settleTime)
            output.feedSample(Sample.finishedText)
            SampleTerminalOutput.feed(
                Self.clearScreen + Sample.editorTerminalText, into: output.realSessions[Self.movedTab]
            )
            try await SnapshotRenderer.render(
                window.window, name: "readme-editor-terminal", appearance: name, in: directory,
                backdrop: ReadmeSnapshotTests.backdrop(appearance),
                terminalViews: output.realSessions.compactMap { $0.view as? NSView }
            )
            await window.close()
        }
    }

    /// `terminal-tabs` (0.1.10): the Quillnote window in the Tabs layout, the diff of `NoteStore.swift` and the three
    /// agent terminals all in the editor strip, the first agent tab active and showing its finished run.
    @Test(.enabled(if: SnapshotRenderer.isEnabled)) func terminalTabs() async throws {
        let directory = try #require(try SnapshotRenderer.outputDirectory())
        for (name, appearance) in SnapshotRenderer.appearances {
            let output = SampleTerminalOutput()
            let sessions = output.sessions(titles: Sample.editorTabTitles)
            let window = try #require(await WebsiteSnapshotWindow(
                appearance: appearance, sessions: sessions, sidebarTab: .changes,
                bottomPanelHeight: Self.heroPanelHeight, size: BranchSnapshotWindow.windowSize
            ))
            let workspace = window.workspace
            let terminal = workspace.terminal
            await SnapshotSessions.openTabs(sessions.count, in: terminal)
            terminal.claudeTabIDs = Set(Sample.claudeTabs.map { terminal.tabs[$0].id })
            terminal.codexTabIDs = [terminal.tabs[Sample.codexTab].id]
            try await ReadmeSnapshotTests.openDiff(in: window)
            terminal.select(id: terminal.tabs[0].id)
            await workspace.showTerminalsAsTabs().value
            #expect(terminal.panelTabs.isEmpty)
            #expect(workspace.editorTabs.activeTab?.terminal === terminal.tabs[0])
            try await Task.sleep(for: SnapshotRenderer.settleTime)
            output.feedSample(Sample.finishedText)
            try await SnapshotRenderer.render(
                window.window, name: "readme-terminal-tabs", appearance: name, in: directory,
                backdrop: ReadmeSnapshotTests.backdrop(appearance),
                terminalViews: output.realSessions.compactMap { $0.view as? NSView }
            )
            await window.close()
        }
    }
}
