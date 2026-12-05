import AppKit
import CoreKit
@testable import EditorKit
import Testing

/// The real system find bar on a split diff, serialized with the other bar tests (the bars share the find pasteboard,
/// which each test puts back).
extension DiffFindBarTests {
    private static func line(_ kind: GitDiffLineKind, _ text: String) -> GitDiffLine {
        GitDiffLine(kind: kind, text: text, oldLineNumber: 1, newLineNumber: 1)
    }

    private func document(_ lines: [GitDiffLine]) -> DiffDocument {
        let hunk = GitDiffHunk(
            oldStart: 1, oldCount: lines.count, newStart: 1, newCount: lines.count, heading: "", lines: lines
        )
        return DiffRowBuilder.document(hunks: [hunk], language: .plainText)
    }

    private func withSplitBar(
        document: DiffDocument = DiffSplitTextTests.document,
        style: DiffViewStyle = .split,
        focusingNewColumn: Bool = false,
        _ body: (DiffViewHandle, DiffLinesController, NSWindow) async throws -> Void
    ) async throws {
        let pasteboard = NSPasteboard(name: .find)
        let saved = pasteboard.string(forType: .string)
        defer {
            pasteboard.clearContents()
            pasteboard.setString(saved ?? "", forType: .string)
        }
        let handle = DiffViewHandle()
        handle.document = document
        let controller = DiffLinesController(handle: handle, style: style, configuration: Self.configuration)
        let window = NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: 800, height: 400),
            styleMask: [.titled], backing: .buffered, defer: false
        )
        window.isReleasedWhenClosed = false
        window.contentView = controller.container
        window.contentView?.layoutSubtreeIfNeeded()
        TestWindowScreen.orderFront(window)
        defer {
            controller.dismantle()
            window.close()
        }
        if focusingNewColumn, let right = controller.columns.last {
            window.makeFirstResponder(right.view)
        }
        handle.perform(.showFindInterface)
        try await Task.sleep(for: Self.barOpening)
        try await body(handle, controller, window)
    }

    /// Which column and row the current match is in; exactly one column may hold it.
    private func current(_ controller: DiffLinesController) throws -> (side: DiffSplitPlace.Side, row: Int) {
        let left = try #require(controller.columns.first)
        let right = try #require(controller.columns.last)
        let selected = [left, right].filter { $0.view.selection.length > 0 }
        #expect(selected.count == 1, "the current match is in one column")
        let column = try #require(selected.first)
        #expect(column.view.findMatches.contains(column.view.selection))
        return (column === left ? .old : .new, column.view.column.row(containing: column.view.selection.location))
    }

    @Test func splitCountCoversBothColumns() async throws {
        try await withSplitBar { handle, controller, window in
            try type("needle", in: window)
            #expect(await until { handle.findMatchCount == 9 })
            #expect(controller.columns.first?.view.findMatches.count == 4)
            #expect(controller.columns.last?.view.findMatches.count == 5)
        }
    }

    @Test func splitNextAndPreviousWalkReadingOrderAndWrap() async throws {
        try await withSplitBar { handle, controller, window in
            try type("needle", in: window)
            #expect(await until { handle.findMatchCount == 9 })
            let left = try #require(controller.columns.first)
            let expected: [(DiffSplitPlace.Side, Int)] = [
                (.old, 0), (.new, 0), (.old, 1), (.new, 1), (.old, 2), (.new, 4), (.new, 4), (.old, 6), (.new, 8),
                (.old, 0), // Wrapped.
            ]
            for (index, step) in expected.enumerated() {
                if index > 0 {
                    let before = try current(controller)
                    let beforeRange = left.view.selection
                    let rightBefore = try #require(controller.columns.last).view.selection
                    left.view.performTextFinderAction(action(.nextMatch))
                    #expect(await until {
                        left.view.selection != beforeRange
                            || controller.columns.last?.view.selection != rightBefore
                    }, "next moved from \(before)")
                }
                let now = try current(controller)
                #expect(now.side == step.0 && now.row == step.1, "step \(index)")
            }
            left.view.performTextFinderAction(action(.previousMatch))
            #expect(await until { (try? current(controller))?.row == 8 })
            let wrapped = try current(controller)
            #expect(wrapped.side == .new && wrapped.row == 8)
        }
    }

    @Test func aMatchInTheRightColumnScrollsThatColumnOnly() async throws {
        let wide = String(repeating: "word ", count: 120) + "needle" + String(repeating: " tail", count: 120)
        var lines = (0 ..< 200).map { Self.line(.context, "row \($0)") }
        lines[150] = Self.line(.addition, wide)
        try await withSplitBar(document: document(lines)) { handle, controller, window in
            let left = try #require(controller.columns.first)
            let right = try #require(controller.columns.last)
            let leftX = left.scrollOrigin.x
            try type("needle", in: window)
            #expect(await until { handle.findMatchCount == 1 })
            let rect = try #require(right.view.rects(forCharacterRange: right.view.selection)?.first).rectValue
            let clip = right.scrollView.contentView
            let inset = max(left.topInset, right.topInset)
            #expect(await until { rect.minY >= clip.bounds.minY + inset && rect.maxY <= clip.bounds.maxY })
            #expect(await until { right.scrollOrigin.x > 0 }, "the column scrolled sideways to the match")
            let trailing = right.scrollOrigin.x + clip.bounds.width - clip.contentInsets.left
            #expect(rect.maxX <= trailing - EditorLayout.diffCutRowFadeWidth, "clear of the row's fade")
            #expect(rect.minX >= right.scrollOrigin.x)
            #expect(left.scrollOrigin.x == leftX, "the other column keeps its sideways scroll")
            #expect(left.scrollOrigin.y == right.scrollOrigin.y, "the rows stay level")
        }
    }

    @Test func aSelectionInTheOtherColumnTakesOverFromTheCurrentMatch() async throws {
        try await withSplitBar { handle, controller, window in
            try type("needle", in: window)
            #expect(await until { handle.findMatchCount == 9 })
            let left = try #require(controller.columns.first)
            let right = try #require(controller.columns.last)
            #expect(left.view.selection.length > 0)
            right.view.selection = NSRange(location: 1, length: 3)
            #expect(left.view.selection.length == 0)
            #expect(right.view.selection.length == 3)
        }
    }

    @Test func newTextIsSearchedAgainInBothColumns() async throws {
        try await withSplitBar { handle, controller, window in
            try type("needle", in: window)
            #expect(await until { handle.findMatchCount == 9 })
            try await Task.sleep(for: Self.barOpening) // The finder ignores a request in the turn its search ends.
            handle.document = document([Self.line(.context, "only needle")])
            #expect(await until { handle.findMatchCount == 2 })
            let left = try #require(controller.columns.first)
            #expect(NSMaxRange(left.view.selection) <= left.view.column.length)
            let now = try current(controller)
            #expect(now.side == .old)
        }
    }

    @Test func switchingStyleWithFindOpenLeavesNothingStale() async throws {
        try await withSplitBar { handle, controller, window in
            try type("needle", in: window)
            #expect(await until { handle.findMatchCount == 9 })
            controller.update(handle: handle, style: .unified, configuration: Self.configuration)
            #expect(await until { handle.findMatchCount == 0 })
            #expect(controller.columns.count == 1)
            #expect(controller.columns.first?.view.selection.length == 0)
            handle.perform(.showFindInterface)
            try await Task.sleep(for: Self.barOpening)
            try type("needle", in: window)
            #expect(await until { handle.findMatchCount == 7 })
            controller.update(handle: handle, style: .split, configuration: Self.configuration)
            #expect(await until { handle.findMatchCount == 0 })
            #expect(controller.columns.count == 2)
            handle.perform(.showFindInterface)
            try await Task.sleep(for: Self.barOpening)
            try type("needle", in: window)
            #expect(await until { handle.findMatchCount == 9 })
        }
    }

    @Test func theBarOpensOnTheFocusedColumnAndSearchesBoth() async throws {
        try await withSplitBar(focusingNewColumn: true) { handle, controller, window in
            let right = try #require(controller.columns.last)
            #expect(right.scrollView.isFindBarVisible)
            #expect(controller.columns.first?.scrollView.isFindBarVisible == false)
            try type("needle", in: window)
            #expect(await until { handle.findMatchCount == 9 })
        }
    }

    @Test func aContextRowCountsOncePerColumnWithTheSameMatchingRule() async throws {
        let lines = [Self.line(.context, "Résumé Needle needle"), Self.line(.context, "plain")]
        for (query, perColumn) in [("needle", 2), ("NEEDLE", 2), ("résumé", 1)] {
            try await withSplitBar(document: document(lines), style: .unified) { handle, _, window in
                try type(query, in: window)
                #expect(await until { handle.findMatchCount == perColumn }, "unified: \(query)")
            }
            try await withSplitBar(document: document(lines)) { handle, _, window in
                try type(query, in: window)
                #expect(await until { handle.findMatchCount == perColumn * 2 }, "split: \(query)")
            }
        }
    }
}
