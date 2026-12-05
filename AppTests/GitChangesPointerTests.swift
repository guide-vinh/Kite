import AppKit
import CoreKit
@testable import Kite
import SwiftUI
import Testing

/// The Changes list under the pointer, in the real project window (fakes only): ⇧ and ⌘ clicks as mouse events to the
/// table, and the row's context menu as the table builds it. Nothing is posted outside this app's own queue.
@MainActor
@Suite(.serialized)
struct GitChangesPointerTests {
    private typealias Factory = GitStatusFactory
    private static let english = Locale(identifier: "en")

    /// The rows' files: rows are found by name (section header rows are rows of the list too).
    private enum Row {
        static let staged = "s.txt"
        static let first = "m.txt"
        static let second = "n.txt"
        static let third = "o.txt"
        static let untracked = "u.txt"
        static let conflicted = "c.txt"
    }

    private static let status = Factory.status(changes: [
        Factory.change("s.txt", index: .modified),
        Factory.change("m.txt", worktree: .modified),
        Factory.change("n.txt", worktree: .modified),
        Factory.change("o.txt", worktree: .modified),
        Factory.change("u.txt", worktree: .untracked, kind: .untracked),
    ], root: SnapshotProject.root)

    private static let merge = Factory.status(changes: [
        Factory.change("c.txt", kind: .unmerged),
    ], root: SnapshotProject.root)

    private func id(_ path: String, _ section: GitSectionKind = .unstaged) -> GitChangeRowID {
        GitChangeRowID(section: section, path: GitRepositoryPath(path))
    }

    private func open(_ status: GitRepositoryStatus = Self.status) async throws -> (ToolWindowsWindow, NSTableView) {
        let harness = try await ToolWindowsWindow.make(
            sidebarVisible: true, terminalVisible: false, sessions: [], gitStatus: status
        )
        #expect(await Poll.until { harness.workspace.git.changedFileCount > 0 })
        harness.workspace.toggleToolWindow(.changes)
        #expect(await Poll.until { harness.workspace.toolWindows.focusedToolWindow == .changes }, "list focused")
        harness.workspace.changes.onOpen = nil // The fake project has no such files to show.
        harness.workspace.changes.onOpenDiff = nil
        let table = try #require(harness.window.firstResponder as? NSTableView)
        #expect(await Poll.until { table.numberOfRows > 1 })
        return (harness, table)
    }

    private func event(
        _ type: NSEvent.EventType,
        row name: String,
        in table: NSTableView,
        modifiers: NSEvent.ModifierFlags = []
    ) throws -> NSEvent {
        let row = try #require(AccessibilityNodeWalker.row(named: name, in: table), "the row of \(name)")
        let rect = table.rect(ofRow: row)
        let point = table.convert(NSPoint(x: rect.midX, y: rect.midY), to: nil)
        return try #require(NSEvent.mouseEvent(
            with: type, location: point, modifierFlags: modifiers, timestamp: ProcessInfo.processInfo.systemUptime,
            windowNumber: table.window?.windowNumber ?? 0, context: nil, eventNumber: 0, clickCount: 1, pressure: 1
        ))
    }

    /// A click: the table tracks the mouse until the up event already in the queue.
    private func click(row: String, in table: NSTableView, modifiers: NSEvent.ModifierFlags = []) throws {
        try NSApp.postEvent(event(.leftMouseUp, row: row, in: table, modifiers: modifiers), atStart: false)
        try table.mouseDown(with: event(.leftMouseDown, row: row, in: table, modifiers: modifiers))
    }

    private func menu(row: String, in table: NSTableView) throws -> NSMenu {
        try #require(table.menu(for: event(.rightMouseDown, row: row, in: table)), "the table offers a menu")
    }

    private func titles(_ actions: GitChangeRowAction...) -> [String] {
        actions.map { $0.title(locale: Self.english) }
    }

    private var reviewHunks: String {
        String(localized: "git.hunk.review", table: "Git", bundle: LocalizedBundle.bundle(for: Self.english))
    }

    /// The menu's items before its first separator: the Git ones.
    private func gitItems(of menu: NSMenu) -> [String] {
        Array(menu.items.prefix { !$0.isSeparatorItem }).map(\.title)
    }

    @Test func shiftClickSelectsTheRange() async throws {
        let (harness, table) = try await open()
        let model = harness.workspace.changes
        try click(row: Row.first, in: table)
        #expect(await Poll.until { model.selection == [id("m.txt")] }, "\(model.selection)")
        try click(row: Row.third, in: table, modifiers: .shift)
        #expect(await Poll.until { model.selection == [id("m.txt"), id("n.txt"), id("o.txt")] }, "\(model.selection)")
        await harness.close()
    }

    @Test func commandClickAddsAndRemovesOneRow() async throws {
        let (harness, table) = try await open()
        let model = harness.workspace.changes
        try click(row: Row.first, in: table)
        #expect(await Poll.until { model.selection == [id("m.txt")] }, "\(model.selection)")
        try click(row: Row.third, in: table, modifiers: .command)
        #expect(await Poll.until { model.selection == [id("m.txt"), id("o.txt")] }, "\(model.selection)")
        try click(row: Row.first, in: table, modifiers: .command)
        #expect(await Poll.until { model.selection == [id("o.txt")] }, "\(model.selection)")
        await harness.close()
    }

    @Test func theMenuOffersWhatTheRowOffers() async throws {
        let (harness, table) = try await open()
        // Review Hunks… (HUNKS) for tracked changes only: an untracked file's diff is one whole-file hunk.
        #expect(try gitItems(of: menu(row: Row.staged, in: table)) == titles(.unstage) + [reviewHunks])
        #expect(try gitItems(of: menu(row: Row.first, in: table)) == titles(.stage, .discard) + [reviewHunks])
        #expect(try gitItems(of: menu(row: Row.untracked, in: table)) == titles(.stage, .discard))
        let items = try menu(row: Row.first, in: table).items
        #expect(items.count > 3, "the file items follow: \(items.map(\.title))")
        await harness.close()
    }

    @Test func aConflictedRowsMenuOffersOnlyMarkResolved() async throws {
        let (harness, table) = try await open(Self.merge)
        #expect(try gitItems(of: menu(row: Row.conflicted, in: table)) == titles(.markResolved))
        await harness.close()
    }

    @Test func theMenuActsOnTheRow() async throws {
        let (harness, table) = try await open()
        let menu = try menu(row: Row.first, in: table)
        let title = GitChangeRowAction.stage.title(locale: Self.english)
        let stage = try #require(menu.items.firstIndex { $0.title == title })
        menu.performActionForItem(at: stage)
        await harness.workspace.changes.waitUntilIdle()
        #expect(await Poll.until {
            await harness.project.fixture.index.calls == [.stage([GitRepositoryPath("m.txt")])]
        })
        await harness.close()
    }

    @Test func theMenusDiscardOnlyAsks() async throws {
        let (harness, table) = try await open()
        let menu = try menu(row: Row.first, in: table)
        let title = GitChangeRowAction.discard.title(locale: Self.english)
        let discard = try #require(menu.items.firstIndex { $0.title == title })
        menu.performActionForItem(at: discard)
        let model = harness.workspace.changes
        #expect(await Poll.until { model.discardRequest != nil })
        #expect(await harness.project.fixture.index.calls.isEmpty)
        model.cancelDiscard()
        await harness.close()
    }
}
