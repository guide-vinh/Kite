import AppKit
@testable import EditorKit
import Testing

/// Folds never hide the caret, a selection or a find result, and edits move or unfold them (step 44 item 5).
@MainActor
@Suite(.serialized, .findPasteboard) // The find tests share the system find pasteboard.
struct FoldingRevealTests {
    /// The sample with `first` (line 1) folded, and its region.
    private static func foldedFirst() throws -> (EditorHarness, FoldRegion) {
        let harness = FoldingSample.harness()
        let region = try #require(FoldingSample.region(harness, line: 1))
        harness.controller.toggleFold(atLine: 1)
        try #require(harness.buffer.folds.folds == [region.hidden])
        return (harness, region)
    }

    @Test func aCaretOrSelectionEndInsideAFoldUnfoldsIt() throws {
        let (harness, region) = try Self.foldedFirst()
        defer { harness.close() }
        harness.textView.setSelectedRange(NSRange(location: region.hidden.lowerBound, length: 0))
        harness.textView.setSelectedRange(NSRange(location: region.hidden.upperBound, length: 0))
        #expect(harness.buffer.hasFolds) // Right before and right after the placeholder: drawn.
        harness.textView.setSelectedRange(NSRange(location: 0, length: region.hidden.upperBound + 1))
        #expect(harness.buffer.hasFolds) // A selection around the whole fold keeps it.
        harness.textView.setSelectedRange(NSRange(location: 0, length: region.hidden.lowerBound + 3))
        #expect(!harness.buffer.hasFolds) // Its end is inside.
        harness.controller.toggleFold(atLine: 1)
        harness.textView.setSelectedRange(NSRange(location: region.hidden.lowerBound + 5, length: 0))
        #expect(!harness.buffer.hasFolds)
        #expect(harness.textView.selectedRange().location == region.hidden.lowerBound + 5)
    }

    @Test func goToLineAndOpenAtAPositionUnfold() throws {
        let (harness, region) = try Self.foldedFirst()
        defer { harness.close() }
        harness.buffer.goTo(line: 3, column: 5) // Line 3 (1-based) is inside the fold.
        #expect(!harness.buffer.hasFolds)
        harness.controller.toggleFold(atLine: 1)
        harness.buffer.requestSelection(NSRange(location: region.hidden.lowerBound + 2, length: 4))
        #expect(!harness.buffer.hasFolds)
        harness.controller.toggleFold(atLine: 1)
        harness.textView.scrollRangeToVisible(NSRange(location: region.hidden.lowerBound + 2, length: 0))
        #expect(!harness.buffer.hasFolds) // A range scrolled into view, as the find bar does with a match.
    }

    /// How long the find bar may take to search (bounded wait), the time it needs to open (it drops text typed in the
    /// instant it opens, as in `DiffFindBarTests`), and the time its match indicator needs before the view may go.
    private static let findWait: Duration = .seconds(5)
    private static let barOpening: Duration = .milliseconds(300)
    private static let findSettle: Duration = .milliseconds(500)

    /// Shows the find bar, types `string` into its field and waits until `done` holds or `wait` ends; returns
    /// `done()`. The finder shows its current match (scrolled to, with its indicator) while its field has the
    /// keyboard. The bar writes the system find pasteboard: the old string is put back. The bar is closed and its
    /// indicator given time to finish before returning (its delayed update must not outlive the text view).
    private static func find(
        _ string: String,
        in harness: EditorHarness,
        wait: Duration = findWait,
        until done: () -> Bool
    ) async throws -> Bool {
        let pasteboard = NSPasteboard(name: .find)
        let saved = pasteboard.string(forType: .string)
        defer {
            pasteboard.clearContents()
            pasteboard.setString(saved ?? "", forType: .string)
        }
        TestWindowScreen.orderFront(harness.window)
        harness.window.makeFirstResponder(harness.textView)
        perform(.showFindInterface, in: harness)
        try await Task.sleep(for: barOpening)
        let field = try #require(harness.window.firstResponder as? NSTextView, "the bar's field has the keyboard")
        field.selectAll(nil)
        field.insertText(string, replacementRange: field.selectedRange())
        let clock = ContinuousClock()
        let deadline = clock.now + wait
        while clock.now < deadline, !done() {
            try await Task.sleep(for: .milliseconds(10))
        }
        let result = done()
        perform(.hideFindInterface, in: harness)
        try await Task.sleep(for: findSettle)
        return result
    }

    private static func perform(_ action: NSTextFinder.Action, in harness: EditorHarness) {
        let item = NSMenuItem()
        item.tag = action.rawValue
        harness.textView.performTextFinderAction(item)
    }

    /// The find bar shows its current match (`scrollRangeToVisible` / `showFindIndicator`): a match in a fold
    /// unfolds it; a match outside every fold leaves them alone.
    @Test func aFindResultInsideAFoldUnfoldsIt() async throws {
        let (harness, region) = try Self.foldedFirst()
        defer { harness.close() }
        let match = harness.buffer.storage.mutableString.range(of: "value(1)")
        #expect(region.hidden.contains(match.location))
        #expect(try await Self.find("value(1)", in: harness) { !harness.buffer.hasFolds })
    }

    @Test func aFindResultOutsideTheFoldsLeavesThem() async throws {
        let (harness, _) = try Self.foldedFirst()
        defer { harness.close() }
        #expect(try await !Self.find("Sample", in: harness, wait: Self.findSettle) { !harness.buffer.hasFolds })
        #expect(harness.buffer.hasFolds)
    }

    @Test func everyCaretOfSeveralUnfoldsItsFold() throws {
        let (harness, region) = try Self.foldedFirst()
        defer { harness.close() }
        let second = try #require(FoldingSample.region(harness, line: 4))
        harness.controller.toggleFold(atLine: 4)
        harness.textView.setCarets(CaretSet(ranges: [
            NSRange(location: 0, length: 0),
            NSRange(location: second.hidden.lowerBound + 3, length: 0),
        ]))
        #expect(harness.buffer.folds.folds == [region.hidden]) // The extra caret's fold opened, not the other.
        #expect(harness.textView.multiCarets?.carets.count == 2)
    }

    @Test func selectNextOccurrenceInsideAFoldUnfoldsIt() throws {
        let (harness, _) = try Self.foldedFirst()
        defer { harness.close() }
        let second = try #require(FoldingSample.region(harness, line: 4))
        harness.controller.toggleFold(atLine: 4)
        harness.controller.toggleFold(atLine: 1)
        let first = harness.buffer.storage.mutableString.range(of: "value")
        harness.textView.setSelectedRange(first)
        #expect(harness.controller.selectNextOccurrence())
        #expect(!harness.buffer.folds.folds.contains(second.hidden))
        #expect(harness.textView.caretSet.ranges.count == 2)
    }

    @Test func typingWithSeveralCaretsOutsideKeepsTheFoldAndMovesIt() throws {
        let (harness, region) = try Self.foldedFirst()
        defer { harness.close() }
        let hidden = FoldingSample.hiddenText(harness, region.hidden)
        let lastLine = harness.buffer.lineIndex.lineStart(7)
        harness.textView.setCarets(CaretSet(ranges: [
            NSRange(location: 0, length: 0),
            NSRange(location: lastLine, length: 0),
        ]))
        harness.type("x")
        let fold = try #require(harness.buffer.folds.folds.first)
        #expect(fold == region.hidden.lowerBound + 1 ..< region.hidden.upperBound + 1)
        #expect(FoldingSample.hiddenText(harness, fold) == hidden)
        #expect(harness.buffer.text.hasPrefix("xstruct"))
    }

    @Test func editsBeforeAFoldMoveItAndUndoMovesItBack() throws {
        let (harness, region) = try Self.foldedFirst()
        defer { harness.close() }
        let hidden = FoldingSample.hiddenText(harness, region.hidden)
        harness.textView.setSelectedRange(NSRange(location: 0, length: 0))
        harness.type("// note\n")
        harness.finishEvent()
        var fold = try #require(harness.buffer.folds.folds.first)
        #expect(FoldingSample.hiddenText(harness, fold) == hidden)
        #expect(FoldingSample.shownLines(harness) == [0, 1, 2, 5, 6, 7, 8, 9])
        harness.buffer.undoManager.undo()
        fold = try #require(harness.buffer.folds.folds.first)
        #expect(fold == region.hidden)
        #expect(harness.buffer.text == FoldingSample.text)
        harness.textView.scrollRangeToVisible(NSRange(location: fold.lowerBound + 2, length: 0))
        #expect(!harness.buffer.hasFolds) // The undo ended its text change: scrolling to a hidden range unfolds.
    }

    @Test func anEditTouchingAFoldUnfoldsItAndShowsItsLines() throws {
        let (harness, region) = try Self.foldedFirst()
        defer { harness.close() }
        harness.textView.setSelectedRange(NSRange(location: region.hidden.lowerBound, length: 0))
        harness.type(" ")
        #expect(!harness.buffer.hasFolds) // Typed right before the placeholder.
        #expect(FoldingSample.shownLines(harness) == Array(0 ... 8))
        harness.controller.toggleFold(atLine: 1)
        let fold = try #require(harness.buffer.folds.folds.first)
        harness.textView.setSelectedRange(NSRange(location: fold.upperBound, length: 1))
        harness.textView.delete(nil) // The closing brace right after the placeholder.
        #expect(!harness.buffer.hasFolds)
        #expect(FoldingSample.fragmentCount(harness) == 8)
    }

    @Test func anEditOfTheStorageWithoutTheViewDropsTheFoldAndLaysItOutAgain() throws {
        let (harness, region) = try Self.foldedFirst()
        defer { harness.close() }
        harness.buffer.storage.replaceCharacters(
            in: NSRange(location: region.hidden.lowerBound + 3, length: 1),
            with: ""
        )
        #expect(!harness.buffer.hasFolds)
        harness.highlight() // Before drawing.
        #expect(harness.buffer.droppedFoldRanges.isEmpty)
        #expect(!FoldingSample.isNullGlyph(harness, at: region.hidden.lowerBound + 3))
        #expect(FoldingSample.shownLines(harness) == Array(0 ... 8))
    }

    @Test func reloadingTheTextDropsEveryFold() throws {
        let (harness, _) = try Self.foldedFirst()
        defer { harness.close() }
        harness.buffer.replaceAll(with: FoldingSample.text + "// more\n")
        #expect(!harness.buffer.hasFolds)
        #expect(FoldingSample.shownLines(harness) == Array(0 ... 9))
    }
}
