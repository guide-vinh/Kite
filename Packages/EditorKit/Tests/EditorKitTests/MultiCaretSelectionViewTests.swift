import AppKit
@testable import EditorKit
import Testing

/// Several carets in a hosted editor: adding them (⌥-click, rectangular selection, Select Next Occurrence), moving
/// them, Escape, and what follows the primary caret.
@MainActor
struct MultiCaretSelectionViewTests {
    static let text = "alpha\nbeta\ngamma\n"

    /// A ⌥-click at `offset` through `mouseDown`'s seam; the tracking places AppKit's caret there, as AppKit does.
    private func optionClick(_ harness: EditorHarness, at offset: Int) {
        harness.textView.handleMouseDown(at: offset, modifiers: .option, clickCount: 1) {
            harness.textView.setSelectedRange(NSRange(location: offset, length: 0))
        }
    }

    private func carets(_ harness: EditorHarness, at offsets: [Int]) {
        harness.textView.setCarets(CaretSet(offsets.map(Caret.init(at:))))
    }

    @Test func optionClickAddsACaretAndRemovesAnExtraOne() {
        let harness = EditorHarness(text: Self.text)
        defer { harness.close() }
        harness.textView.setSelectedRange(NSRange(location: 2, length: 0))
        optionClick(harness, at: 8)
        #expect(harness.textView.multiCarets?.carets.map(\.head) == [2, 8])
        #expect(harness.textView.selectedRange() == NSRange(location: 8, length: 0), "AppKit holds the primary")
        optionClick(harness, at: 13)
        #expect(harness.textView.multiCarets?.count == 3)
        optionClick(harness, at: 8)
        #expect(harness.textView.multiCarets?.carets.map(\.head) == [2, 13])
        optionClick(harness, at: 2)
        #expect(harness.textView.multiCarets == nil, "one caret left: back to AppKit's selection")
        #expect(harness.textView.selectedRange() == NSRange(location: 13, length: 0))
    }

    @Test func aRectangularSelectionBecomesTheCarets() {
        let harness = EditorHarness(text: Self.text)
        defer { harness.close() }
        let ranges = [
            NSRange(location: 1, length: 2),
            NSRange(location: 7, length: 2),
            NSRange(location: 12, length: 2),
        ]
        harness.textView.setSelectedRanges(
            ranges.map { NSValue(range: $0) },
            affinity: .downstream,
            stillSelecting: true
        )
        #expect(harness.textView.multiCarets == nil, "not while the mouse is still dragging")
        harness.textView.setSelectedRanges(
            ranges.map { NSValue(range: $0) },
            affinity: .downstream,
            stillSelecting: false
        )
        #expect(harness.textView.multiCarets?.ranges == ranges)
        #expect(harness.textView.selectedRanges.map(\.rangeValue) == [ranges[2]], "the last range is primary")
        harness.type("Z")
        #expect(harness.buffer.text == "aZha\nbZa\ngZma\n")
    }

    @Test func aClickWithoutOptionReturnsToOneCaret() {
        let harness = EditorHarness(text: Self.text)
        defer { harness.close() }
        carets(harness, at: [1, 7, 12])
        harness.textView.setSelectedRange(NSRange(location: 3, length: 0))
        #expect(harness.textView.multiCarets == nil)
        #expect(harness.textView.selectedRange() == NSRange(location: 3, length: 0))
    }

    @Test func caretsAreKeptAcrossATabSwitch() {
        let harness = EditorHarness(text: Self.text)
        defer { harness.close() }
        carets(harness, at: [1, 7, 12])
        let first = harness.buffer
        let configuration = harness.controller.configuration
        harness.controller.update(buffer: EditorBuffer(text: "other"), configuration: configuration)
        #expect(harness.textView.multiCarets == nil)
        harness.controller.update(buffer: first, configuration: configuration)
        #expect(harness.textView.multiCarets?.carets.map(\.head) == [1, 7, 12])
    }

    @Test func escapeReturnsToThePrimaryCaret() {
        let harness = EditorHarness(text: Self.text)
        defer { harness.close() }
        harness.textView.setCarets(CaretSet([Caret(at: 1), Caret(at: 12), Caret(at: 7)]))
        harness.textView.doCommand(by: #selector(NSResponder.cancelOperation(_:)))
        #expect(harness.textView.multiCarets == nil)
        #expect(harness.textView.selectedRange() == NSRange(location: 7, length: 0))
    }

    @Test func arrowsMoveEveryCaretAndMergeTheOnesThatMeet() {
        let harness = EditorHarness(text: Self.text)
        defer { harness.close() }
        carets(harness, at: [1, 7])
        harness.textView.doCommand(by: #selector(NSResponder.moveDown(_:)))
        #expect(harness.textView.multiCarets?.carets.map(\.head) == [7, 12])
        harness.textView.doCommand(by: #selector(NSResponder.moveRightAndModifySelection(_:)))
        #expect(harness.textView.multiCarets?.ranges == [
            NSRange(location: 7, length: 1),
            NSRange(location: 12, length: 1),
        ])
        harness.textView.doCommand(by: #selector(NSResponder.moveToLeftEndOfLine(_:)))
        #expect(harness.textView.multiCarets?.carets.map(\.head) == [6, 11])
        harness.textView.doCommand(by: #selector(NSResponder.moveUp(_:)))
        harness.textView.doCommand(by: #selector(NSResponder.moveUp(_:)))
        #expect(harness.textView.multiCarets == nil, "both carets met at the start")
        #expect(harness.textView.selectedRange() == NSRange(location: 0, length: 0))
    }

    @Test func scrollingKeepsTheCarets() {
        let harness = EditorHarness(text: Self.text)
        defer { harness.close() }
        carets(harness, at: [1, 7])
        harness.textView.doCommand(by: #selector(NSResponder.scrollPageDown(_:)))
        #expect(harness.textView.multiCarets?.count == 2)
    }

    @Test func anotherCommandActsOnThePrimaryCaretOnly() {
        let harness = EditorHarness(text: Self.text)
        defer { harness.close() }
        carets(harness, at: [3, 9])
        harness.textView.doCommand(by: #selector(NSResponder.deleteWordBackward(_:)))
        #expect(harness.textView.multiCarets == nil)
        #expect(harness.buffer.text == "alpha\na\ngamma\n")
    }

    @Test func selectNextOccurrenceSelectsTheWordThenAddsTheNextAndScrollsToIt() throws {
        let filler = String(repeating: "filler line\n", count: 200)
        let harness = EditorHarness(text: "name = 1\n" + filler + "name = 2\n")
        defer { harness.close() }
        harness.controller.scrollView.display()
        harness.textView.setSelectedRange(NSRange(location: 2, length: 0))
        #expect(harness.buffer.selectNextOccurrence())
        #expect(harness.textView.multiCarets == nil)
        #expect(harness.textView.selectedRange() == NSRange(location: 0, length: 4))
        #expect(harness.buffer.selectNextOccurrence())
        let second = NSRange(location: 9 + (filler as NSString).length, length: 4)
        #expect(harness.textView.multiCarets?.ranges == [NSRange(location: 0, length: 4), second])
        #expect(harness.textView.selectedRange() == second, "the new one is primary")
        let rect = try #require(harness.textView.caretRect(at: second.location))
        #expect(harness.textView.visibleRect.intersects(rect), "scrolled into view")
        #expect(!harness.buffer.selectNextOccurrence(), "no occurrence left")
        #expect(harness.textView.multiCarets?.count == 2)
    }

    @Test func theBracketHighlightFollowsThePrimaryCaret() {
        let harness = EditorHarness(text: "f(a)\ng[b]\n")
        defer { harness.close() }
        harness.textView.setCarets(CaretSet([Caret(at: 2), Caret(at: 7)]))
        #expect(harness.textView.bracketPair == BracketPair(open: 6, close: 8))
        harness.textView.setCarets(CaretSet([Caret(at: 7), Caret(at: 2)]))
        #expect(harness.textView.bracketPair == BracketPair(open: 1, close: 3))
    }

    @Test(.tags(.rendering), .runsRendering) func extraCaretsAndSelectionsAreDrawn() throws {
        let harness = EditorHarness(text: Self.text)
        defer { harness.close() }
        harness.textView.setSelectedRange(NSRange(location: 1, length: 0))
        let one = try image(of: harness.textView)
        carets(harness, at: [1, 8])
        let twoCarets = try image(of: harness.textView)
        #expect(one != twoCarets)
        harness.textView.setCarets(CaretSet([Caret(at: 1), Caret(range: NSRange(location: 7, length: 3))], primary: 0))
        let withSelection = try image(of: harness.textView)
        #expect(withSelection != twoCarets)
        #expect(harness.textView.caretSet.ranges.count == 2)
    }

    private func image(of view: NSView) throws -> Data {
        view.display()
        let rect = NSRect(x: 0, y: 0, width: 200, height: 60)
        let rep = try #require(view.bitmapImageRepForCachingDisplay(in: rect))
        view.cacheDisplay(in: rect, to: rep)
        return try #require(rep.tiffRepresentation)
    }
}
