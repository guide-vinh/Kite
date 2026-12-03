import AppKit
import CoreKit
@testable import Kite
import SwiftUI
import Testing

/// Opt-in visual evidence (`KITE_SNAPSHOT_DIR`, files `dragtabs-*`) of DRAGTABS' insertion line: the project window
/// with a diff tab and a terminal in the editor strip and two pills in the panel, while a panel pill hovers the editor
/// strip between the diff tab and the terminal (`dragtabs-editor-*`), and while the editor strip's terminal hovers the
/// panel's strip before its first pill (`dragtabs-panel-*`). A live drag cannot be drawn offscreen (no drag image, no
/// pointer), so the drag state is set as the drop delegate sets it. Two variants: light English and dark Vietnamese.
@MainActor
@Suite(.tags(.rendering), .runsRendering)
struct TabStripDropSnapshotTests {
    private static let variants: [(appearance: String, name: NSAppearance.Name, language: String)] = [
        ("light", .aqua, "en"), ("dark", .darkAqua, "vi"),
    ]

    @Test(.enabled(if: SnapshotRenderer.isEnabled)) func insertionLines() async throws {
        let directory = try #require(try SnapshotRenderer.outputDirectory())
        for variant in Self.variants {
            var options = BranchSnapshotWindow.Options(theme: .kiteSky, size: .medium, appearance: variant.name)
            options.sidebarTab = .changes
            options.status = .success(GitChangesSample.all)
            options.localeIdentifier = variant.language
            options.sessions = SnapshotSessions.threeTabs()
            let window = try #require(await BranchSnapshotWindow(options))
            let workspace = window.workspace
            await SnapshotSessions.openTabs(3, in: workspace.terminal)
            await window.project.fixture.diff.setResult(.success(.diff(GitFileDiff(change: .modified))))
            let url = SnapshotProject.root.appending(path: GitChangesSample.wordCounter, directoryHint: .notDirectory)
            let key = DiffTabKey(path: GitRepositoryPath(GitChangesSample.wordCounter), side: .unstaged)
            await workspace.editorTabs.openDiff(key, url: url, repository: SnapshotProject.root, mode: .permanent)
            let upper = workspace.terminal.tabs[1]
            await workspace.moveTerminalToEditorArea(upper.id)?.value
            let pill = try #require(workspace.terminal.panelTabs.last)

            workspace.beginTabDrag(.panelTerminal(pill.id))
            workspace.tabDrag.target = .init(strip: .editor, slot: 1)
            try await Task.sleep(for: SnapshotRenderer.settleTime)
            #expect(workspace.tabDrag.chipFrames(workspace.editorTabs.tabs.map(\.id), in: .editor).count == 2)
            try await SnapshotRenderer.render(
                window.window, name: "dragtabs-editor-\(variant.language)", appearance: variant.appearance,
                in: directory
            )

            let chip = try #require(workspace.editorTabs.tab(forTerminal: upper.id))
            workspace.beginTabDrag(.editorTab(chip.id))
            workspace.tabDrag.target = .init(strip: .panel, slot: 0)
            try await Task.sleep(for: SnapshotRenderer.settleTime)
            #expect(workspace.tabDrag.chipFrames(workspace.terminal.panelTabs.map(\.id), in: .panel).count == 2)
            try await SnapshotRenderer.render(
                window.window, name: "dragtabs-panel-\(variant.language)", appearance: variant.appearance,
                in: directory
            )
            await window.close()
        }
    }
}
