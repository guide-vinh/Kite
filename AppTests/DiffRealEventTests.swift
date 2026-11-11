import AppKit
import CoreKit
import EditorKit
@testable import Kite
import SwiftUI
import Testing

/// A diff tab under real events (brief 29B r4 fix 1, F2, F4). The menu's closures read the key window's focused values
/// and the hosted app has no key window, so the menu half is in `KeymapMenuLiveTests+Diff`: here the state those items
/// read comes from real events, and then the item's own code runs.
@MainActor
@Suite(.serialized)
struct DiffRealEventTests {
    private typealias Factory = GitStatusFactory

    private static var lines: GitDiffResult {
        .diff(GitFileDiff(change: .modified, hunks: DiffSnapshotSample.hunks))
    }

    private static var manyHunks: GitDiffResult {
        .diff(GitFileDiff(change: .modified, hunks: DiffSnapshotSample.manyHunks))
    }

    private static let status = Factory.status(changes: [
        Factory.change("m.txt", worktree: .modified),
    ], root: SnapshotProject.root)

    private func route(_ hosted: DiffHostedWindow) -> CloseCommandRouter.Route {
        CloseCommandRouter.route(
            terminalFocused: hosted.workspace.terminal.isTerminalFocused,
            hasTerminalTabs: !hosted.workspace.terminal.tabs.isEmpty,
            editorFocused: hosted.tabs.isEditorFocused,
            hasEditorTab: hosted.tabs.activeTab != nil,
            isProjectWindowFront: true,
            hasWindow: true
        )
    }

    @Test func commandWClosesTheDiffWithFocusInIt() async throws {
        let hosted = try await DiffHostedWindow.open(result: Self.lines)
        let column = try #require(await hosted.columns().first)
        #expect(!hosted.tabs.isEditorFocused, "before the click the keyboard is not in the diff")
        try hosted.click(column, at: NSPoint(x: 60, y: 30))
        #expect(hosted.window.firstResponder === column)
        #expect(await Poll.until { route(hosted) == .closeEditorTab })
        #expect(await hosted.tabs.closeActive())
        #expect(hosted.tabs.tabs.isEmpty)
        await hosted.close()
    }

    @Test func commandFOpensTheBarAndTypingChangesTheCount() async throws {
        try await DiffHostedWindow.keepingFindPasteboard {
            let hosted = try await DiffHostedWindow.open(result: Self.lines)
            let column = try #require(await hosted.columns().first)
            #expect(hosted.tabs.activeDiffHasText, "the Find item is enabled")
            FindMenuRouter.perform(.showFindInterface, workspace: hosted.workspace, window: hosted.window)
            let scrollView = try #require(column.enclosingScrollView)
            #expect(await Poll.until { scrollView.isFindBarVisible })
            let handle = try #require(hosted.handle)
            let text = try #require(handle.document?.unified.text).lowercased()
            // The bar settles a moment after the last key, so the count is waited for, never read in passing.
            try await hosted.search(for: "lo")
            let wide = text.components(separatedBy: "lo").count - 1
            #expect(await Poll.until { handle.findMatchCount == wide })
            try await DiffHostedWindow.typeKeys("ngestl", in: hosted.window)
            let narrow = text.components(separatedBy: "longestl").count - 1
            #expect(narrow > 0 && narrow < wide)
            #expect(await Poll.until { handle.findMatchCount == narrow })
            await hosted.close()
        }
    }

    @Test func aDragSelectsAndCopyGoesToThePasteboard() async throws {
        let pasteboard = NSPasteboard(name: NSPasteboard.Name("kite.tests.diff.\(UUID().uuidString)"))
        defer { pasteboard.releaseGlobally() }
        let general = NSPasteboard.general.changeCount
        let hosted = try await DiffHostedWindow.open(result: Self.lines)
        let column = try #require(await hosted.columns().first)
        let handle = try #require(hosted.handle)
        handle.pasteboard = pasteboard
        let row = CGFloat(Layout.diffHunkRowHeight.base) + CGFloat(Layout.diffRowHeight.base) / 2
        let start = column.convert(NSPoint(x: 70, y: row), to: nil)
        let end = column.convert(NSPoint(x: 220, y: row), to: nil)
        try hosted.mouse(.leftMouseDown, at: start, on: column)
        try hosted.mouse(.leftMouseDragged, at: end, on: column)
        try hosted.mouse(.leftMouseUp, at: end, on: column)
        #expect(column.tryToPerform(#selector(NSText.copy(_:)), with: nil), "what Edit > Copy sends")
        let copied = try #require(pasteboard.string(forType: .string))
        let text = try #require(handle.document?.unified.text)
        #expect(copied.count > 5)
        #expect(text.contains(copied))
        #expect(NSPasteboard.general.changeCount == general, "the real pasteboard is left alone")
        await hosted.close()
    }

    @Test func openInFinderPressedReachesTheRevealer() async throws {
        let binary = GitDiffResult.diff(GitFileDiff(change: .modified, isBinary: true))
        let hosted = try await DiffHostedWindow.open(result: binary)
        #expect(await Poll.until { hosted.probe.frames[.emptyStateAction] != nil })
        try await Task.sleep(for: SnapshotRenderer.settleTime)
        try hosted.click(.emptyStateAction)
        let url = SnapshotProject.root.appending(path: DiffHostedWindow.path, directoryHint: .notDirectory)
        #expect(await Poll.until { hosted.hosted.project.fixture.revealer.revealed == [url] })
        await hosted.close()
    }

    @Test func openReadOnlyPressedOpensTheFile() async throws {
        let url = SnapshotProject.root.appending(path: DiffHostedWindow.path, directoryHint: .notDirectory)
        let hosted = try await DiffHostedWindow.open(
            result: .tooLarge, sizes: GitDiffSizes(old: 4_400_000, new: 4_404_000)
        )
        #expect(await Poll.until { hosted.probe.frames[.emptyStateAction] != nil })
        try await Task.sleep(for: SnapshotRenderer.settleTime)
        try hosted.click(.emptyStateAction)
        #expect(await Poll.until { hosted.tabs.activeTab?.diff == nil && hosted.tabs.activeTab?.url == url })
        await hosted.close()
    }

    // MARK: ⌥↓ / ⌥↑ with the keyboard in the Changes list

    private func listWindow() async throws -> ToolWindowsWindow {
        let harness = try await ToolWindowsWindow.make(
            sidebarVisible: true, terminalVisible: false, sessions: [], gitStatus: Self.status
        )
        await harness.project.fixture.diff.setResult(.success(Self.manyHunks))
        harness.workspace.sidebarTab = .changes
        #expect(await Poll.until { harness.workspace.git.changedFileCount > 0 })
        harness.workspace.toggleToolWindow(.changes)
        #expect(await Poll.until { harness.workspace.toolWindows.focusedToolWindow == .changes }, "list focused")
        return harness
    }

    private func press(_ action: ShortcutAction, in harness: ToolWindowsWindow) throws {
        let shortcut = try #require(ShortcutRegistry.keymap(for: .kiteClassic).shortcut(for: action))
        try harness.window.sendEvent(RealKeyEvent.keyDown(for: shortcut))
    }

    private func clip(in harness: ToolWindowsWindow) throws -> NSClipView {
        let content = try #require(harness.window.contentView)
        let column = DiffHostedWindow.descendants(of: content)
            .first { String(describing: type(of: $0)) == "DiffColumnView" }
        return try #require(column?.enclosingScrollView?.contentView)
    }

    @Test func hunkKeysActOnTheDiffFromTheChangesList() async throws {
        let harness = try await listWindow()
        let id = GitChangeRowID(section: .unstaged, path: GitRepositoryPath("m.txt"))
        harness.workspace.changes.userSelected([id])
        #expect(await Poll.until { harness.workspace.editorTabs.activeTab?.diff?.content.document != nil })
        await harness.workspace.editorTabs.activeTab?.diff?.waitUntilIdle()
        try await Task.sleep(for: SnapshotRenderer.settleTime)
        let clip = try clip(in: harness)
        let top = clip.bounds.minY
        try press(.nextDiffHunk, in: harness)
        #expect(await Poll.until { clip.bounds.minY > top }, "⌥↓ moved the diff")
        let moved = clip.bounds.minY
        try press(.nextDiffHunk, in: harness)
        #expect(await Poll.until { clip.bounds.minY > moved }, "and again")
        try press(.previousDiffHunk, in: harness)
        #expect(await Poll.until { clip.bounds.minY == moved }, "⌥↑ went back")
        #expect(harness.window.firstResponder is NSTableView, "the keyboard stays in the list")
        #expect(harness.workspace.changes.selection == [id], "the list's selection did not move")
        await harness.close()
    }

    /// Nothing to move: the key is left to the list, which treats it as ↓.
    @Test func withAFileTabActiveTheKeyStaysTheLists() async throws {
        let harness = try await listWindow()
        #expect(harness.workspace.editorTabs.activeTab?.diff == nil)
        let selection = harness.workspace.changes.selection
        try press(.nextDiffHunk, in: harness)
        #expect(await Poll.until { harness.workspace.changes.selection != selection })
        await harness.close()
    }
}
