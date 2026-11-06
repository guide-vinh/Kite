import AppKit
import CoreKit
import EditorKit
@testable import Kite
import Testing

/// What ⌘W does with a diff tab open, end to end in one test each (brief 29B ⌘W focus): real clicks and keys move the
/// keyboard, then `commandW` decides and acts as `TerminalCommands.performClose()` does. The hosted app has no key
/// window, so the menu's focused values are empty here: `KeymapMenuLiveTests+Diff` proves the key reaches the item.
@MainActor
@Suite(.serialized)
struct DiffCommandWFocusTests {
    /// Rows of `GitChangesSample.all` in the table: the Staged header, then its files.
    private enum Row {
        static let wordCounter = 1
        static let other = 2
    }

    private static var lines: GitDiffResult {
        .diff(GitFileDiff(change: .modified, hunks: DiffSnapshotSample.hunks))
    }

    private func route(_ hosted: DiffHostedWindow) -> CloseCommandRouter.Route {
        CloseCommandRouter.route(
            terminalFocused: hosted.workspace.terminal.isTerminalFocused,
            hasTerminalTabs: !hosted.workspace.terminal.tabs.isEmpty,
            editorFocused: hosted.tabs.isEditorFocused,
            hasEditorTab: hosted.tabs.activeTab != nil,
            hasWindow: true
        )
    }

    /// ⌘W as the menu item runs it. The window itself stays: the route says it would close.
    @discardableResult
    private func commandW(_ hosted: DiffHostedWindow) async -> CloseCommandRouter.Route {
        let route = route(hosted)
        if route == .closeEditorTab {
            _ = await hosted.tabs.closeActive() // A clean diff tab: nothing asks first.
        }
        return route
    }

    private func table(_ hosted: DiffHostedWindow) async throws -> NSTableView {
        let content = try #require(hosted.window.contentView)
        func found() -> NSTableView? {
            DiffHostedWindow.descendants(of: content).lazy.compactMap { $0 as? NSTableView }.first
        }
        #expect(await Poll.until { (found()?.numberOfRows ?? 0) > Row.other })
        return try #require(found())
    }

    private func mouseEvent(_ type: NSEvent.EventType, at point: NSPoint, in window: NSWindow) throws -> NSEvent {
        try #require(NSEvent.mouseEvent(
            with: type, location: point, modifierFlags: [], timestamp: ProcessInfo.processInfo.systemUptime,
            windowNumber: window.windowNumber, context: nil, eventNumber: 0, clickCount: 1, pressure: 1
        ))
    }

    /// A click on `view`, as `NSWindow.sendEvent` delivers one: the window gives the view the keyboard, then the view
    /// tracks the mouse until the up event already in this app's own queue.
    private func click(_ view: NSView, at point: NSPoint) throws {
        let window = try #require(view.window)
        let location = view.convert(point, to: nil)
        #expect(window.makeFirstResponder(view))
        try NSApp.postEvent(mouseEvent(.leftMouseUp, at: location, in: window), atStart: false)
        try view.mouseDown(with: mouseEvent(.leftMouseDown, at: location, in: window))
    }

    private func click(row: Int, in table: NSTableView) throws {
        let rect = table.rect(ofRow: row)
        try click(table, at: NSPoint(x: rect.midX, y: rect.midY))
    }

    /// The real story's start: the row is clicked, so clicking it again later selects nothing new.
    private func openFromRow() async throws -> (DiffHostedWindow, NSTableView, NSView) {
        let hosted = try await DiffHostedWindow.open(result: Self.lines)
        let table = try await table(hosted)
        let replaced = await hosted.columns().first
        try click(row: Row.wordCounter, in: table)
        #expect(await Poll.until { hosted.tabs.activeTab?.diff?.key.side == .staged }, "the row opened its diff")
        await hosted.tabs.activeTab?.diff?.waitUntilIdle()
        // The model moves first: the preview's old lines stay on screen until the view catches up.
        #expect(await Poll.until { await hosted.columns().first.map { $0 !== replaced } ?? false }, "new lines shown")
        try await Task.sleep(for: SnapshotRenderer.settleTime)
        return try await (hosted, table, #require(hosted.columns().first))
    }

    /// Opens the bar and types in it: the keyboard is in the field, inside the column's scroll view.
    private func search(_ hosted: DiffHostedWindow, column: NSView) async throws {
        FindMenuRouter.perform(.showFindInterface, workspace: hosted.workspace, window: hosted.window)
        let scrollView = try #require(column.enclosingScrollView)
        #expect(await Poll.until { scrollView.isFindBarVisible })
        try await hosted.search(for: "lo")
        let responder = try #require(hosted.window.firstResponder as? NSView)
        #expect(responder !== column && responder.isDescendant(of: scrollView), "the bar has the keyboard")
    }

    private func commitField(_ hosted: DiffHostedWindow) throws -> CommitTextView {
        let content = try #require(hosted.window.contentView)
        let field = DiffHostedWindow.descendants(of: content).lazy.compactMap { $0 as? CommitTextView }.first
        return try #require(field)
    }

    @Test func theFindBarStraightToTheChangesListLeavesTheTab() async throws {
        try await DiffHostedWindow.keepingFindPasteboard {
            let (hosted, table, column) = try await openFromRow()
            try hosted.click(column, at: NSPoint(x: 60, y: 30))
            try await search(hosted, column: column)
            #expect(await Poll.until { route(hosted) == .closeEditorTab }, "the bar counts as the editor")
            try click(row: Row.wordCounter, in: table)
            #expect(hosted.window.firstResponder === table)
            #expect(await Poll.until { route(hosted) != .closeEditorTab }, "the list has the keyboard")
            #expect(await commandW(hosted) == .closeWindow)
            #expect(hosted.tabs.activeTab?.diff != nil, "the diff tab stays")
            await hosted.close()
        }
    }

    @Test func theFindBarStraightToTheCommitFieldLeavesTheTab() async throws {
        try await DiffHostedWindow.keepingFindPasteboard {
            let (hosted, _, column) = try await openFromRow()
            try hosted.click(column, at: NSPoint(x: 60, y: 30))
            try await search(hosted, column: column)
            try click(commitField(hosted), at: NSPoint(x: 10, y: 10))
            #expect(hosted.window.firstResponder is CommitTextView)
            #expect(await Poll.until { route(hosted) != .closeEditorTab }, "the field has the keyboard")
            #expect(await commandW(hosted) == .closeWindow)
            #expect(hosted.tabs.activeTab?.diff != nil, "the diff tab stays")
            await hosted.close()
        }
    }

    /// The bar opened with the keyboard in the list, the lines never clicked: it is still the editor's.
    @Test func theFindBarOpenedFromTheListClosesTheTab() async throws {
        try await DiffHostedWindow.keepingFindPasteboard {
            let (hosted, _, column) = try await openFromRow()
            #expect(route(hosted) != .closeEditorTab)
            try await search(hosted, column: column)
            #expect(await Poll.until { route(hosted) == .closeEditorTab }, "the bar counts as the editor")
            #expect(await commandW(hosted) == .closeEditorTab)
            #expect(hosted.tabs.tabs.isEmpty)
            await hosted.close()
        }
    }

    @Test func aDiffLineClosesTheTab() async throws {
        let (hosted, _, column) = try await openFromRow()
        #expect(route(hosted) != .closeEditorTab, "the list has the keyboard")
        try hosted.click(column, at: NSPoint(x: 60, y: 30))
        #expect(hosted.window.firstResponder === column)
        #expect(await Poll.until { route(hosted) == .closeEditorTab })
        #expect(await commandW(hosted) == .closeEditorTab)
        #expect(hosted.tabs.tabs.isEmpty)
        await hosted.close()
    }

    @Test func theCommitFieldLeavesTheTab() async throws {
        let (hosted, _, column) = try await openFromRow()
        try hosted.click(column, at: NSPoint(x: 60, y: 30))
        #expect(await Poll.until { route(hosted) == .closeEditorTab })
        try click(commitField(hosted), at: NSPoint(x: 10, y: 10))
        #expect(hosted.window.firstResponder is CommitTextView)
        #expect(await Poll.until { route(hosted) != .closeEditorTab }, "the field has the keyboard")
        #expect(await commandW(hosted) == .closeWindow)
        #expect(hosted.tabs.activeTab?.diff != nil, "the diff tab stays")
        await hosted.close()
    }

    /// Another row replaces the preview: ⌘W is not for the new tab either, the keyboard is in the list.
    @Test func theFindBarToAnotherRowLeavesTheNewTab() async throws {
        try await DiffHostedWindow.keepingFindPasteboard {
            let (hosted, table, column) = try await openFromRow()
            try hosted.click(column, at: NSPoint(x: 60, y: 30))
            try await search(hosted, column: column)
            let shown = hosted.tabs.activeTabID
            try click(row: Row.other, in: table)
            #expect(await Poll.until { hosted.tabs.activeTabID != shown }, "the row opened its diff")
            #expect(await Poll.until { route(hosted) != .closeEditorTab })
            #expect(await commandW(hosted) == .closeWindow)
            #expect(hosted.tabs.activeTab?.diff != nil, "the new diff tab stays")
            await hosted.close()
        }
    }
}
