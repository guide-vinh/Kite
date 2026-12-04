import AppKit
import CoreKit
@testable import Kite
import SwiftUI
import Testing

/// Opt-in visual evidence (`KITE_SNAPSHOT_DIR`, files `split-*`) of SPLIT (ADR 2026-12-04 editor-split-panes): the
/// edge drop zone's highlight while a tab hovers the right edge of an unsplit editor area (`split-drop`), a terminal
/// (a real Kite terminal view with invented output) beside a diff (`split-terminal-diff`), two terminals side by side
/// (`split-terminals`), the same at the minimum window width (`split-narrow`) and with the editor area maximized
/// (`split-maximized`). Light English and dark Vietnamese. A live drag cannot be drawn offscreen, so the highlight's
/// edge is set as the drop delegate sets it.
@MainActor
@Suite(.tags(.rendering), .runsRendering)
struct EditorSplitSnapshotTests {
    private static let variants: [(appearance: String, name: NSAppearance.Name, language: String)] = [
        ("light", .aqua, "en"), ("dark", .darkAqua, "vi"),
    ]
    /// The second terminal's invented agent session.
    static let agentText = [
        "~/work/lumen % lumen-agent",
        "> Add a retry with backoff to the fetch loop",
        "",
        "  Read Sources/Lumen/Fetcher.swift (84 lines)",
        "  Edit Sources/Lumen/Fetcher.swift  +18 -3",
        "  Run swift test --filter FetcherTests",
        "    Executed 12 tests, with 0 failures",
        "",
        "  Done: retries 3 times, 0.5 s doubling each time.",
        "> ",
    ].joined(separator: "\r\n")

    @Test(.enabled(if: SnapshotRenderer.isEnabled)) func splitScenes() async throws {
        let directory = try #require(try SnapshotRenderer.outputDirectory())
        for variant in Self.variants {
            let scene = try await SplitScene(variant: variant)
            let name = "split-\(variant.language)"
            scene.workspace.tabDrag.edgeTarget = .secondary // The diff's chip hovering the right edge.
            try await scene.shot("\(name)-drop", in: directory)
            scene.workspace.tabDrag.edgeTarget = nil
            await scene.splitTheDiff()
            try await scene.shot("\(name)-terminal-diff", in: directory)
            await scene.addTheSecondTerminal()
            try await scene.shot("\(name)-terminals", in: directory)
            scene.workspace.toolWindows.toggleEditorMaximized()
            try await scene.shot("\(name)-maximized", in: directory)
            await scene.close()

            let narrow = NSSize(width: Layout.windowMinWidth.base, height: Layout.windowMinHeight.base)
            let small = try await SplitScene(variant: variant, size: narrow)
            await small.splitTheDiff()
            await small.addTheSecondTerminal()
            try await small.shot("\(name)-narrow", in: directory)
            await small.close()
        }
    }
}

/// A project window with a diff tab and a terminal (real view, invented output) in the editor area, two more terminals
/// in the panel (the second one also a real view, an invented agent session).
@MainActor
private final class SplitScene {
    let window: BranchSnapshotWindow
    let left: TerminalPlacementSnapshotScreen
    let right: TerminalPlacementSnapshotScreen
    let appearance: String
    /// Whether the screens show their output (fed once: a second feed would print it again).
    private var isFed = false

    var workspace: WorkspaceViewModel {
        window.workspace
    }

    init(
        variant: (appearance: String, name: NSAppearance.Name, language: String),
        size: NSSize? = nil
    ) async throws {
        appearance = variant.appearance
        left = try TerminalPlacementSnapshotScreen(theme: .kiteSky, appearance: variant.name)
        right = try TerminalPlacementSnapshotScreen(
            theme: .kiteSky, appearance: variant.name, text: EditorSplitSnapshotTests.agentText
        )
        var options = BranchSnapshotWindow.Options(theme: .kiteSky, size: .medium, appearance: variant.name)
        options.sidebarTab = .changes
        options.status = .success(GitChangesSample.all)
        options.localeIdentifier = variant.language
        options.contentSize = size
        var sessions = SnapshotSessions.threeTabs()
        sessions[0] = left.fakeSession(title: SnapshotSessions.threeTabTitles[0])
        sessions[1] = right.fakeSession(title: SnapshotSessions.threeTabTitles[1])
        options.sessions = sessions
        window = try #require(await BranchSnapshotWindow(options))
        await SnapshotSessions.openTabs(3, in: workspace.terminal)
        await window.project.fixture.diff.setResult(.success(.diff(GitChangesSample.diff))) // A real diff on screen.
        let url = SnapshotProject.root.appending(path: GitChangesSample.wordCounter, directoryHint: .notDirectory)
        let key = DiffTabKey(path: GitRepositoryPath(GitChangesSample.wordCounter), side: .unstaged)
        await workspace.editorTabs.openDiff(key, url: url, repository: SnapshotProject.root, mode: .permanent)
        await workspace.moveTerminalToEditorArea(workspace.terminal.tabs[0].id)?.value
    }

    /// The diff's chip dropped on the right edge: terminal left, diff right.
    func splitTheDiff() async {
        guard let diffTab = workspace.editorTabs.tabs.first(where: { $0.diff != nil }) else {
            return
        }
        await workspace.drop(.editorTab(diffTab.id), atEdge: .secondary)?.value
        #expect(workspace.editorTabs.isSplit)
    }

    /// The panel's second terminal dropped on the right pane's strip after the diff, shown there.
    func addTheSecondTerminal() async {
        await workspace.drop(.panelTerminal(workspace.terminal.tabs[1].id), on: .secondaryEditor, atSlot: 1)?.value
    }

    func shot(_ name: String, in directory: URL) async throws {
        try await Task.sleep(for: SnapshotRenderer.settleTime)
        if !isFed {
            left.feed()
            right.feed()
            isFed = true
        }
        try await SnapshotRenderer.render(
            window.window, name: name, appearance: appearance, in: directory, terminalViews: [left.view, right.view]
        )
    }

    func close() async {
        await window.close()
    }
}
