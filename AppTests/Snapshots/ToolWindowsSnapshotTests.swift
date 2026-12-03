import AppKit
@testable import Kite
import Testing

/// Opt-in visual evidence (`KITE_SNAPSHOT_DIR`, files `k-*`), English, JetBrains preset, Kite Sky light and dark:
/// the Go to Line card over an open editor (`k-goto-line`), Recent Files with four open tabs (`k-recent-files`), and
/// every tool window hidden, the editor using the whole window (`k-toolwindows-hidden`), and the sidebar's two
/// segments without Search (`k-sidebar-no-search`). Fakes only.
@MainActor
@Suite(.tags(.rendering), .runsRendering)
struct ToolWindowsSnapshotTests {
    private static let files = ["AppEnvironment.swift", "WorkspaceViewModel.swift", "WordCounter.swift", "Sample.swift"]
        .map { SnapshotProject.root.appending(path: $0, directoryHint: .notDirectory) }

    @Test(.enabled(if: SnapshotRenderer.isEnabled)) func goToLineCard() async throws {
        try await render("k-goto-line") { workspace in
            workspace.showGoToLine()
            workspace.goToLine.query = "42"
            #expect(workspace.goToLine.isPresented)
        }
    }

    @Test(.enabled(if: SnapshotRenderer.isEnabled)) func recentFilesCard() async throws {
        try await render("k-recent-files") { workspace in
            workspace.showRecentFiles()
            #expect(workspace.quickOpen.isPresented)
            #expect(workspace.editorTabs.tabs.count >= 3)
        }
    }

    @Test(.enabled(if: SnapshotRenderer.isEnabled)) func everyToolWindowHidden() async throws {
        try await render("k-toolwindows-hidden", sidebarVisible: false, terminalVisible: false) { workspace in
            #expect(ToolWindow.allCases.allSatisfy { !workspace.toolWindows.isVisible($0) })
        }
    }

    /// The sidebar with its two segments, Files and Changes, and no Search segment (step 25 round C2: Find in Files
    /// is a popup): `k-sidebar-no-search`.
    @Test(.enabled(if: SnapshotRenderer.isEnabled)) func sidebarWithoutTheSearchSegment() async throws {
        try await render("k-sidebar-no-search") { workspace in
            #expect(workspace.toolWindows.isVisible(.files))
            #expect(SidebarTab.allCases == [.files, .changes, .run]) // Run: step 47.
        }
    }

    private func render(
        _ name: String,
        sidebarVisible: Bool = true,
        terminalVisible: Bool = true,
        configure: (WorkspaceViewModel) -> Void
    ) async throws {
        guard let directory = try SnapshotRenderer.outputDirectory() else {
            return // Opt-in only.
        }
        for (appearanceName, appearance) in RenderMatrix(suite: Self.self).appearances() {
            let harness = try await ToolWindowsWindow.make(
                sidebarVisible: sidebarVisible, terminalVisible: terminalVisible, appearance: appearance,
                files: Self.files
            )
            if terminalVisible {
                await SnapshotSessions.openTabs(3, in: harness.workspace.terminal) // A new tab shows the panel.
            }
            try await Task.sleep(for: SnapshotRenderer.settleTime)
            configure(harness.workspace)
            try await SnapshotRenderer.render(harness.window, name: name, appearance: appearanceName, in: directory)
            await harness.close()
        }
    }
}
