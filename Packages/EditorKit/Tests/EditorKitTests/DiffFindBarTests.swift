import AppKit
import CoreKit
@testable import EditorKit
import Testing

/// The real system find bar on a hosted diff: text typed into its field, matches, the current match, new text. The bar
/// writes to the system's find pasteboard, so each test puts the old string back. Serialized: the bars share it.
@MainActor
@Suite(.serialized, .findPasteboard)
struct DiffFindBarTests {
    static let wait: Duration = .seconds(5)
    /// The bar drops text typed in the instant it opens (measured: no search runs), so a test lets it open first.
    static let barOpening: Duration = .milliseconds(300)
    private static let color = TerminalColor(rgb: 0x808080)

    static var configuration: DiffViewConfiguration {
        DiffViewConfiguration(
            fontName: nil, fontSize: 12.5, tabWidth: 4,
            metrics: DiffMetrics(
                rowHeight: 19, hunkRowHeight: 24, barWidth: 3, numberColumnWidth: 36, numberTrailingInset: 8,
                signColumnWidth: 20, emphasisRadius: 3, trailingInset: 16, numberFontSize: 11.5, hunkFontSize: 11.5
            ),
            syntax: SyntaxPalette(
                background: color, foreground: color, selection: color, currentLine: color, lineNumber: color,
                lineNumberCurrent: color, gutterBackground: color, insertionPoint: color, keyword: color,
                string: color, comment: color, number: color, type: color, function: color, punctuation: color
            ),
            colors: DiffPalette(
                addedBackground: color, removedBackground: color, addedEmphasis: color, removedEmphasis: color,
                addedText: color, removedText: color, gutterAdded: color, gutterRemoved: color,
                hunkBackground: color, hunkText: color, filler: color, separator: color,
                conflict: DiffConflictColors(
                    markerBackground: color, oursBackground: color, theirsBackground: color, markerBar: color,
                    oursBar: color, theirsBar: color
                )
            )
        )
    }

    private func document(lines: Int, text: String = "needle") -> DiffDocument {
        let list = (0 ..< lines).map {
            GitDiffLine(kind: .context, text: "line \($0) \(text)", oldLineNumber: $0 + 1, newLineNumber: $0 + 1)
        }
        let hunk = GitDiffHunk(oldStart: 1, oldCount: lines, newStart: 1, newCount: lines, heading: "", lines: list)
        return DiffRowBuilder.document(hunks: [hunk], language: .plainText)
    }

    private func withBar(
        lines: Int = 30,
        style: DiffViewStyle = .unified,
        _ body: (DiffViewHandle, DiffColumnController, NSWindow) async throws -> Void
    ) async throws {
        let pasteboard = NSPasteboard(name: .find)
        let saved = pasteboard.string(forType: .string)
        defer {
            pasteboard.clearContents()
            pasteboard.setString(saved ?? "", forType: .string)
        }
        let handle = DiffViewHandle()
        handle.document = document(lines: lines)
        let controller = DiffLinesController(handle: handle, style: style, configuration: Self.configuration)
        let window = NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: 800, height: 400),
            styleMask: [.titled], backing: .buffered, defer: false
        )
        window.isReleasedWhenClosed = false
        window.contentView = controller.container
        window.contentView?.layoutSubtreeIfNeeded()
        TestWindowScreen.orderFront(window)
        defer { window.close() }
        handle.perform(.showFindInterface)
        try await Task.sleep(for: Self.barOpening)
        try await body(handle, #require(controller.columns.first), window)
    }

    func type(_ text: String, in window: NSWindow) throws {
        let editor = try #require(window.firstResponder as? NSTextView, "the bar's field has the keyboard")
        editor.selectAll(nil)
        editor.insertText(text, replacementRange: editor.selectedRange())
    }

    func until(_ condition: @MainActor () -> Bool) async -> Bool {
        let clock = ContinuousClock()
        let deadline = clock.now + Self.wait
        while clock.now < deadline {
            if condition() {
                return true
            }
            await Task.yield()
            try? await Task.sleep(for: .milliseconds(5)) // Cancelled: the loop's next check answers.
        }
        return condition()
    }

    func action(_ action: NSTextFinder.Action) -> NSMenuItem {
        let item = NSMenuItem()
        item.tag = action.rawValue
        return item
    }

    @Test func typedTextFindsMatchesAndTheFirstIsCurrent() async throws {
        try await withBar { handle, column, window in
            try type("needle", in: window)
            #expect(await until { handle.findMatchCount == 30 })
            #expect(column.view.selectedText == "needle")
            try type("line 7", in: window)
            #expect(await until { handle.findMatchCount == 1 })
            #expect(column.view.selectedText == "line 7")
        }
    }

    @Test func nextAndPreviousMoveTheCurrentMatch() async throws {
        try await withBar { handle, column, window in
            try type("needle", in: window)
            #expect(await until { handle.findMatchCount == 30 })
            let first = column.view.selection
            column.view.performTextFinderAction(action(.nextMatch))
            #expect(await until { column.view.selection != first })
            let second = column.view.selection
            #expect(second.location > first.location)
            #expect(column.view.findMatches.contains(second))
            column.view.performTextFinderAction(action(.previousMatch))
            #expect(await until { column.view.selection == first })
        }
    }

    @Test func aMatchBelowTheFoldComesIntoViewClearOfTheBar() async throws {
        try await withBar(lines: 200) { handle, column, window in
            try type("line 150 ", in: window)
            #expect(await until { handle.findMatchCount == 1 })
            let rect = try #require(column.view.rects(forCharacterRange: column.view.selection)?.first).rectValue
            let clip = column.scrollView.contentView
            #expect(await until { rect.minY >= clip.bounds.minY + clip.contentInsets.top })
            #expect(rect.maxY <= clip.bounds.maxY)
        }
    }

    @Test func newTextIsSearchedAgainWhileTheBarHasTheKeyboard() async throws {
        try await withBar { handle, _, window in
            try type("needle", in: window)
            #expect(await until { handle.findMatchCount == 30 })
            try await Task.sleep(for: Self.barOpening) // The finder ignores a request in the turn its search ends.
            handle.document = document(lines: 10)
            #expect(await until { handle.findMatchCount == 10 })
        }
    }

    /// The finder ends its marking when the keyboard leaves its bar, and new text must not pull the keyboard back.
    @Test func theLinesKeepTheKeyboardWhenNewTextComes() async throws {
        try await withBar { handle, column, window in
            try type("needle", in: window)
            #expect(await until { handle.findMatchCount == 30 })
            window.makeFirstResponder(column.view)
            #expect(await until { handle.findMatchCount == 0 })
            handle.document = document(lines: 10)
            try await Task.sleep(for: Self.barOpening)
            #expect(window.firstResponder === column.view)
        }
    }

    /// The rows of a split diff stay level when the find bar pushes one column down, and after it goes.
    @Test func splitColumnsStayLevelWithTheBar() async throws {
        let handle = DiffViewHandle()
        handle.document = document(lines: 60)
        let controller = DiffLinesController(handle: handle, style: .split, configuration: Self.configuration)
        let window = NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: 800, height: 400),
            styleMask: [.titled], backing: .buffered, defer: false
        )
        window.isReleasedWhenClosed = false
        window.contentView = controller.container
        window.contentView?.layoutSubtreeIfNeeded()
        TestWindowScreen.orderFront(window)
        defer { window.close() }
        let left = try #require(controller.columns.first)
        let right = try #require(controller.columns.last)
        func top(_ column: DiffColumnController) -> CGFloat {
            column.view.convert(NSPoint.zero, to: nil).y
        }
        window.makeFirstResponder(right.view)
        let before = top(right)
        handle.perform(.showFindInterface)
        #expect(right.scrollView.isFindBarVisible)
        #expect(await until { top(right) != before }, "the bar pushed the rows down")
        #expect(await until { top(left) == top(right) })
        right.view.performTextFinderAction(action(.hideFindInterface))
        #expect(await until { top(right) == before })
        #expect(await until { top(left) == before })
    }

    @Test func closingTheBarClearsTheMatches() async throws {
        try await withBar { handle, column, window in
            try type("needle", in: window)
            #expect(await until { handle.findMatchCount == 30 })
            column.view.performTextFinderAction(action(.hideFindInterface))
            #expect(await until { handle.findMatchCount == 0 })
            #expect(!column.scrollView.isFindBarVisible)
        }
    }
}
