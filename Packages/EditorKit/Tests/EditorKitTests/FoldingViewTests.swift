import AppKit
@testable import EditorKit
import Testing

/// Folding in the editor view (step 44 item 5): what folding hides and shows, that it never changes the text, the
/// gutter and its markers, the placeholder, and the commands.
@MainActor
struct FoldingViewTests {
    @Test func foldingHidesExactlyTheRegionsLinesAndLeavesTheTextAlone() throws {
        let harness = FoldingSample.harness()
        defer { harness.close() }
        let before = FoldingSample.fragmentCount(harness)
        let region = try #require(FoldingSample.region(harness, line: 1))
        #expect(harness.controller.toggleFold(atLine: 1))
        #expect(FoldingSample.shownLines(harness) == [0, 1, 4, 5, 6, 7, 8])
        #expect(FoldingSample.fragmentCount(harness) == before - 2)
        for offset in region.hidden.dropFirst() {
            #expect(FoldingSample.isNullGlyph(harness, at: offset))
        }
        let placeholder = try #require(harness.layoutManager?.glyphIndexForCharacter(at: region.hidden.lowerBound))
        #expect(harness.layoutManager?.propertyForGlyph(at: placeholder) == .controlCharacter)
        #expect(!FoldingSample.isNullGlyph(harness, at: region.hidden.upperBound))
        #expect(harness.buffer.text == FoldingSample.text) // What Save writes.
        #expect(harness.buffer.changeCount == 0)
        #expect(!harness.buffer.isDirty)
        #expect(!harness.buffer.undoManager.canUndo)
    }

    @Test func unfoldingShowsEveryLineAgain() {
        let harness = FoldingSample.harness()
        defer { harness.close() }
        let before = FoldingSample.fragmentCount(harness)
        harness.controller.toggleFold(atLine: 0)
        #expect(FoldingSample.shownLines(harness) == [0, 8])
        #expect(harness.controller.toggleFold(atLine: 0))
        #expect(FoldingSample.shownLines(harness) == Array(0 ... 8))
        #expect(FoldingSample.fragmentCount(harness) == before)
        #expect(!harness.buffer.undoManager.canUndo)
    }

    @Test func gutterMarkerClickTogglesTheFoldAndOtherClicksDoNot() throws {
        let harness = FoldingSample.harness()
        defer { harness.close() }
        let gutter = harness.controller.gutter
        let marker = try #require(FoldingSample.markerPoint(harness, line: 4))
        #expect(gutter.foldMarkerLine(at: marker) == 4)
        #expect(gutter.clickFoldMarker(at: marker))
        #expect(harness.buffer.hasFolds)
        #expect(FoldingSample.shownLines(harness) == [0, 1, 2, 3, 4, 7, 8])
        #expect(gutter.clickFoldMarker(at: marker))
        #expect(!harness.buffer.hasFolds)
        let numberArea = NSPoint(x: EditorLayout.gutterHorizontalPadding, y: marker.y)
        #expect(!gutter.clickFoldMarker(at: numberArea))
        let noRegion = try #require(FoldingSample.markerPoint(harness, line: 2))
        #expect(!gutter.clickFoldMarker(at: noRegion))
        #expect(!harness.buffer.hasFolds)
    }

    @Test func markersOfOpenRegionsShowOnlyWhileHoveredAndFoldedOnesAlways() {
        let harness = FoldingSample.harness()
        defer { harness.close() }
        let gutter = harness.controller.gutter
        let all = NSRange(location: 0, length: harness.buffer.storage.length)
        let index = harness.buffer.lineIndex
        #expect(gutter.foldMarkers(in: all, index: index, folds: harness.buffer.folds).isEmpty)
        gutter.isHovered = true
        #expect(gutter.foldMarkers(in: all, index: index, folds: harness.buffer.folds) == [
            0: false,
            1: false,
            4: false,
        ])
        harness.controller.toggleFold(atLine: 4)
        gutter.isHovered = false
        #expect(gutter.foldMarkers(in: all, index: index, folds: harness.buffer.folds) == [4: true])
    }

    @Test func gutterHasAMarkerColumnRightOfTheNumbers() {
        let harness = FoldingSample.harness()
        defer { harness.close() }
        let gutter = harness.controller.gutter
        #expect(gutter.foldMarkerColumnWidth > 0)
        #expect(gutter.ruleThickness == gutter.thickness(forLineCount: harness.buffer.lineCount))
        #expect(gutter.ruleThickness > gutter.foldMarkerColumnWidth + 2 * EditorLayout.gutterHorizontalPadding)
    }

    @Test func clickingThePlaceholderUnfolds() throws {
        let harness = FoldingSample.harness()
        defer { harness.close() }
        let region = try #require(FoldingSample.region(harness, line: 1))
        harness.controller.toggleFold(atLine: 1)
        let placeholder = try #require(harness.textView.foldPlaceholders(in: harness.textView.bounds).first)
        #expect(placeholder.fold == region.hidden)
        #expect(placeholder.box.width > 0)
        #expect(!harness.textView.unfoldPlaceholder(at: NSPoint(x: placeholder.box.minX - 30, y: placeholder.box.midY)))
        #expect(harness.buffer.hasFolds)
        #expect(harness.textView.unfoldPlaceholder(at: NSPoint(x: placeholder.box.midX, y: placeholder.box.midY)))
        #expect(!harness.buffer.hasFolds)
        #expect(harness.textView.selectedRange() == NSRange(location: region.hidden.lowerBound, length: 0))
    }

    @Test func foldAtTheCaretFoldsItsLinesRegionElseTheInnermostHoldingIt() throws {
        let harness = FoldingSample.harness()
        defer { harness.close() }
        let first = try #require(FoldingSample.region(harness, line: 1))
        let inside = harness.buffer.range(line: 3, column: 9) // In `value(1)`.
        harness.textView.setSelectedRange(inside)
        #expect(harness.buffer.performFold(.fold))
        #expect(harness.buffer.folds.folds == [first.hidden])
        #expect(harness.textView.selectedRange() == NSRange(location: first.hidden.lowerBound, length: 0))
        let outer = try #require(FoldingSample.region(harness, line: 0))
        #expect(harness.buffer.performFold(.fold)) // Line 1 has no open region: the struct holding the caret.
        #expect(harness.buffer.folds.folds == [outer.hidden, first.hidden])
        #expect(harness.textView.selectedRange() == NSRange(location: outer.hidden.lowerBound, length: 0))
        #expect(harness.buffer.performFold(.unfold)) // The caret's line 0: the struct unfolds.
        #expect(harness.buffer.folds.folds == [first.hidden])
        #expect(!harness.buffer.performFold(.unfold))
    }

    @Test func foldAllAndUnfoldAll() throws {
        let harness = FoldingSample.harness()
        defer { harness.close() }
        let outer = try #require(FoldingSample.region(harness, line: 0))
        harness.textView.setSelectedRange(harness.buffer.range(line: 6, column: 9)) // In `value(2)`.
        #expect(harness.buffer.performFold(.foldAll))
        #expect(harness.buffer.folds.folds.count == 3)
        #expect(FoldingSample.shownLines(harness) == [0, 8])
        #expect(harness.textView.selectedRange() == NSRange(location: outer.hidden.lowerBound, length: 0))
        #expect(!harness.buffer.performFold(.foldAll))
        #expect(harness.buffer.performFold(.unfoldAll))
        #expect(!harness.buffer.hasFolds)
        #expect(!harness.buffer.performFold(.unfoldAll))
        #expect(harness.buffer.text == FoldingSample.text)
        #expect(!harness.buffer.undoManager.canUndo)
    }

    @Test func foldingWorksInAReadOnlyEditorAndWithoutRegionsDoesNothing() {
        let readOnly = FoldingSample.harness(configuration: TestPalette.configuration(isEditable: false))
        defer { readOnly.close() }
        #expect(readOnly.buffer.performFold(.foldAll))
        #expect(FoldingSample.shownLines(readOnly) == [0, 8])
        let flat = FoldingSample.harness("one\ntwo\n")
        defer { flat.close() }
        #expect(!flat.buffer.performFold(.fold))
        #expect(!flat.buffer.performFold(.foldAll))
        #expect(!flat.controller.toggleFold(atLine: 0))
        #expect(!EditorBuffer(text: "a {\n}").performFold(.foldAll)) // No editor shows it.
    }

    @Test func foldsSurviveShowingAnotherBufferAndComingBack() throws {
        let harness = FoldingSample.harness()
        defer { harness.close() }
        let region = try #require(FoldingSample.region(harness, line: 1))
        harness.controller.toggleFold(atLine: 1)
        let other = EditorBuffer(text: "other\n  text\n")
        harness.controller.update(buffer: other, configuration: harness.controller.configuration)
        #expect(FoldingSample.shownLines(harness) == [0, 1, 2])
        harness.controller.update(buffer: harness.buffer, configuration: harness.controller.configuration)
        #expect(harness.buffer.folds.folds == [region.hidden])
        #expect(FoldingSample.shownLines(harness) == [0, 1, 4, 5, 6, 7, 8])
        #expect(FoldingSample.isNullGlyph(harness, at: region.hidden.lowerBound + 1))
    }

    /// An editor built again for the same document (e.g. a view rebuilt by SwiftUI) shows its folds.
    @Test func aNewEditorForTheSameBufferShowsItsFolds() throws {
        let harness = FoldingSample.harness()
        defer { harness.close() }
        let region = try #require(FoldingSample.region(harness, line: 4))
        harness.controller.toggleFold(atLine: 4)
        harness.controller.detach()
        let rebuilt = EditorController(buffer: harness.buffer, configuration: TestPalette.configuration())
        defer { rebuilt.detach() }
        let layoutManager = try #require(rebuilt.textView.layoutManager)
        let glyph = layoutManager.glyphIndexForCharacter(at: region.hidden.lowerBound + 1)
        #expect(layoutManager.propertyForGlyph(at: glyph) == .null)
        #expect(harness.buffer.folds.folds == [region.hidden])
    }

    @Test func softWrapKeepsFoldedLinesHidden() throws {
        var configuration = TestPalette.configuration()
        configuration.wrapsLines = true
        let long = String(repeating: "word ", count: 60)
        let parameters = String(repeating: "a: Int, ", count: 30)
        let text = "func run(\(parameters)) {\n    work(\"\(long)\")\n}\nlet after = \"\(long)\"\n"
        let harness = FoldingSample.harness(text, configuration: configuration)
        defer { harness.close() }
        let unfolded = FoldingSample.fragmentCount(harness)
        #expect(harness.controller.toggleFold(atLine: 0))
        #expect(FoldingSample.shownLines(harness) == [0, 3, 4])
        let folded = FoldingSample.fragmentCount(harness)
        #expect(folded < unfolded)
        #expect(folded >= 4) // The wrapped header and the wrapped last line keep their fragments.
        let region = try #require(FoldingSample.region(harness, line: 0))
        #expect(FoldingSample.hiddenText(harness, region.hidden) == "\n    work(\"\(long)\")\n")
    }

    @Test func whitespaceMarksAndBracketBoxesSkipFoldedText() throws {
        var configuration = TestPalette.configuration()
        configuration.showsWhitespace = true
        let harness = FoldingSample.harness(configuration: configuration)
        defer { harness.close() }
        let marks = harness.textView.whitespaceMarks(in: harness.textView.bounds).count
        harness.controller.toggleFold(atLine: 1)
        let region = try #require(FoldingSample.region(harness, line: 1))
        let hiddenSpaces = FoldingSample.hiddenText(harness, region.hidden).filter { $0 == " " }.count
        #expect(harness.textView.whitespaceMarks(in: harness.textView.bounds).count == marks - hiddenSpaces)
        let text = harness.buffer.storage.mutableString
        let open = text.range(of: "(1)").location
        #expect(harness.textView.bracketBoxes(for: BracketPair(open: open, close: open + 2)).isEmpty)
        let header = BracketPair(open: region.hidden.lowerBound - 1, close: region.hidden.upperBound)
        #expect(harness.textView.bracketBoxes(for: header).count == 2) // `{…}`: both drawn.
    }

    @Test func theTextViewGetsShorterWhenALongRegionFolds() {
        let body = (1 ... 200).map { "    line(\($0))" }.joined(separator: "\n")
        let harness = FoldingSample.harness("func long() {\n\(body)\n}\n")
        defer { harness.close() }
        _ = FoldingSample.fragmentCount(harness)
        let height = harness.textView.frame.height
        #expect(harness.controller.toggleFold(atLine: 0))
        _ = FoldingSample.fragmentCount(harness)
        #expect(harness.textView.frame.height < height)
    }

    /// Bounded wait for the background region finder (another suite may hold the dispatch workers for seconds,
    /// `EditorFindTeardownTests`).
    private static let backgroundWait: Duration = .seconds(10)

    private static func waitForRegionLines(_ lines: Set<Int>, in gutter: LineNumberGutterView) async throws {
        let clock = ContinuousClock()
        let deadline = clock.now + backgroundWait
        while clock.now < deadline, gutter.foldRegionLines() != lines {
            try await Task.sleep(for: .milliseconds(10))
        }
    }

    @Test func theGutterFindsRegionsOffTheMainThreadAndRedraws() async throws {
        let harness = EditorHarness(text: FoldingSample.text)
        defer { harness.close() }
        let gutter = harness.controller.gutter
        #expect(gutter.foldRegionLines().isEmpty) // Not found yet: no marker, nothing waited for.
        try await Self.waitForRegionLines([0, 1, 4], in: gutter)
        #expect(gutter.foldRegionLines() == [0, 1, 4])
        harness.textView.setSelectedRange(NSRange(location: 0, length: 0))
        harness.type("// top\n")
        #expect(gutter.foldRegionLines() == [0, 1, 4]) // The last ones found, until the new ones are.
        try await Self.waitForRegionLines([1, 2, 5], in: gutter)
        #expect(gutter.foldRegionLines() == [1, 2, 5])
    }
}
