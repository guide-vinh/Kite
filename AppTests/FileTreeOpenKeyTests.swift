import AppKit
import CoreKit
@testable import Kite
import SwiftUI
import Testing

/// K04 (ADR 2026-12-15 tree-command-down-opens): ⌘↓ in the focused Files tree opens the selected row, as in Finder,
/// in both presets; as a real key event in the real project window (fakes only, `RealKeyEvent` never posts anything).
@MainActor
struct FileTreeOpenKeyTests {
    private static let packages = SnapshotProject.root.appending(path: "Packages", directoryHint: .isDirectory)

    @Test func commandDownIsOpenInEveryPreset() {
        for preset in [KeymapPreset.kiteClassic, .jetBrains] {
            let keymap = ShortcutRegistry.keymap(for: preset)
            #expect(FileTreeKeyAction.action(key: .downArrow, modifiers: [.command], keymap: keymap) == .open)
            #expect(FileTreeKeyAction.action(key: .downArrow, modifiers: [], keymap: keymap) == nil, "↓ moves")
            #expect(FileTreeKeyAction.keys(in: keymap).contains(.downArrow))
        }
    }

    @Test func commandDownOnAClosedFolderOpensIt() async throws {
        let project = SnapshotProject(gitResult: .success(GitStatusFactory.status(root: SnapshotProject.root)))
        project.fixture.store.set(true, for: AppSettings.sidebarVisible)
        project.fixture.store.set(false, for: AppSettings.terminalVisible)
        let workspace = try #require(await project.open())
        let window = SnapshotRenderer.window(with: ProjectWindowContent(viewModel: workspace), appearance: .aqua)
        #expect(await Poll.until { workspace.tree.rows.contains { $0.node.url == Self.packages } })
        if workspace.tree.isExpanded(Self.packages) {
            _ = await workspace.tree.toggleFolder(at: Self.packages)
        }
        #expect(!workspace.tree.isExpanded(Self.packages))
        await workspace.select(Self.packages).value
        workspace.toggleToolWindow(.files)
        #expect(await Poll.until { workspace.toolWindows.focusedToolWindow == .files }, "tree focused")

        try window.sendEvent(RealKeyEvent.keyDown(for: ShortcutRegistry.openTreeItem))
        #expect(await Poll.until { workspace.tree.isExpanded(Self.packages) }, "⌘↓ opens the folder")
        try window.sendEvent(RealKeyEvent.keyDown(for: ShortcutRegistry.openTreeItem))
        try await Task.sleep(for: SnapshotRenderer.settleTime)
        #expect(workspace.tree.isExpanded(Self.packages), "⌘↓ again keeps it open (it is not a toggle)")
        await project.close()
        window.close()
    }
}
