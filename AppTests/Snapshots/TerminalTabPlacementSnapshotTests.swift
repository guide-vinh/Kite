import AppKit
import CoreKit
@testable import Kite
import SwiftUI
import Testing

/// Opt-in visual evidence (`KITE_SNAPSHOT_DIR`, files `termtab-*`) of TERMTAB: the project window with a diff tab and a
/// terminal (a real Kite terminal view with invented output, `TerminalPlacementSnapshotScreen`) moved into the editor
/// area's strip (the terminal active, the panel keeping the other two), and Chat beside an editor-area terminal
/// (`EditorAreaTerminalsView` with the CHATVIEW sample). Two variants each: light English and dark Vietnamese (run
/// with `-testLanguage vi` for the `String(localized:)` texts). An open `NSMenu` cannot be drawn offscreen, so the
/// chips' context menus are not rendered (their items are in the live check).
@MainActor
@Suite(.tags(.rendering), .runsRendering)
struct TerminalTabPlacementSnapshotTests {
    private static let variants: [(appearance: String, name: NSAppearance.Name, language: String)] = [
        ("light", .aqua, "en"), ("dark", .darkAqua, "vi"),
    ]

    @Test(.enabled(if: SnapshotRenderer.isEnabled)) func terminalTabBesideADiffTab() async throws {
        let directory = try #require(try SnapshotRenderer.outputDirectory())
        for variant in Self.variants {
            var options = BranchSnapshotWindow.Options(theme: .kiteSky, size: .medium, appearance: variant.name)
            options.sidebarTab = .changes
            options.status = .success(GitChangesSample.all)
            options.localeIdentifier = variant.language
            let screen = try TerminalPlacementSnapshotScreen(theme: .kiteSky, appearance: variant.name)
            var sessions = SnapshotSessions.threeTabs()
            sessions[1] = screen.fakeSession(title: SnapshotSessions.threeTabTitles[1])
            options.sessions = sessions
            let window = try #require(await BranchSnapshotWindow(options))
            let workspace = window.workspace
            await SnapshotSessions.openTabs(3, in: workspace.terminal)
            await window.project.fixture.diff.setResult(.success(.diff(GitFileDiff(change: .modified))))
            let url = SnapshotProject.root.appending(path: GitChangesSample.wordCounter, directoryHint: .notDirectory)
            let key = DiffTabKey(path: GitRepositoryPath(GitChangesSample.wordCounter), side: .unstaged)
            await workspace.editorTabs.openDiff(key, url: url, repository: SnapshotProject.root, mode: .permanent)
            let moved = workspace.terminal.tabs[1]
            await workspace.moveTerminalToEditorArea(moved.id)?.value
            #expect(workspace.editorTabs.activeTab?.terminal === moved)
            #expect(workspace.terminal.panelTabs.count == 2)
            try await Task.sleep(for: SnapshotRenderer.settleTime)
            screen.feed()
            try await SnapshotRenderer.render(
                window.window, name: "termtab-strip-\(variant.language)", appearance: variant.appearance, in: directory,
                terminalViews: [screen.view]
            )
            await window.close()
        }
    }

    @Test(.enabled(if: SnapshotRenderer.isEnabled)) func chatBesideAnEditorAreaTerminal() async throws {
        let directory = try #require(try SnapshotRenderer.outputDirectory())
        let project = try ChatSnapshotSample.makeProject()
        defer { try? FileManager.default.removeItem(at: project) } // test cleanup; failure is harmless
        for variant in Self.variants {
            let screen = try TerminalPlacementSnapshotScreen(theme: .kiteSky, appearance: variant.name)
            let sample = try await ChatPaneSnapshotSample(scene: .beside, project: project, firstView: screen.view)
            let tab = sample.terminal.tabs[0]
            sample.terminal.moveToEditorArea(id: tab.id)
            sample.terminal.editorAreaActivated(tab.id)
            let view = EditorAreaTerminalsView(
                terminal: sample.terminal, chat: sample.chat, isInPane: { _ in true }, activeTerminalID: tab.id,
                focusRequest: 0
            )
            .appTheme(TextSizeSnapshotTests.theme(.medium))
            .environment(\.locale, Locale(identifier: variant.language))
            .environment(\.controlActiveState, .key)
            let window = SnapshotRenderer.window(
                with: view, appearance: variant.name, size: NSSize(width: 1100, height: 620)
            )
            try await Task.sleep(for: SnapshotRenderer.settleTime)
            await sample.settle()
            screen.feed()
            try await SnapshotRenderer.render(
                window, name: "termtab-chat-\(variant.language)", appearance: variant.appearance, in: directory,
                terminalViews: [screen.view]
            )
            window.close()
            sample.close()
        }
    }
}
