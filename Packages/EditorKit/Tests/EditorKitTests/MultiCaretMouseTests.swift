import AppKit
@testable import EditorKit
import Testing

/// The mouse-down seam `mouseDown` calls (`handleMouseDown(at:modifiers:clickCount:track:)`): no NSEvent and no
/// tracking loop; `track` stands for AppKit's tracking, setting the selection the way it does at mouse-up.
@MainActor
struct MultiCaretMouseTests {
    static let text = "alpha\nbeta\ngamma\n"

    /// A click at `offset`: AppKit's tracking puts its caret there.
    private func click(_ harness: EditorHarness, at offset: Int, modifiers: NSEvent.ModifierFlags) {
        harness.textView.handleMouseDown(at: offset, modifiers: modifiers, clickCount: 1) {
            harness.textView.setSelectedRange(NSRange(location: offset, length: 0))
        }
    }

    @Test func anOptionClickAddsACaretAndTheTrackingRuns() {
        let harness = EditorHarness(text: Self.text)
        defer { harness.close() }
        harness.textView.setSelectedRange(NSRange(location: 2, length: 0))
        var tracked = 0
        harness.textView.handleMouseDown(at: 8, modifiers: .option, clickCount: 1) {
            tracked += 1
            harness.textView.setSelectedRange(NSRange(location: 8, length: 0))
        }
        #expect(tracked == 1)
        #expect(harness.textView.multiCarets?.carets.map(\.head) == [2, 8])
        #expect(harness.textView.multiCarets?.primary.head == 8, "the added caret is primary")
        click(harness, at: 13, modifiers: [.option, .capsLock])
        #expect(harness.textView.multiCarets?.carets.map(\.head) == [2, 8, 13])
    }

    @Test func anOptionClickOnAnExtraCaretRemovesIt() {
        let harness = EditorHarness(text: Self.text)
        defer { harness.close() }
        harness.textView.setCarets(CaretSet([Caret(at: 2), Caret(at: 8), Caret(at: 13)]))
        click(harness, at: 8, modifiers: .option)
        #expect(harness.textView.multiCarets?.carets.map(\.head) == [2, 13])
        click(harness, at: 2, modifiers: .option)
        #expect(harness.textView.multiCarets == nil, "one caret left: AppKit's selection alone")
        #expect(harness.textView.selectedRange() == NSRange(location: 13, length: 0))
    }

    @Test func aPlainClickReturnsToOneCaret() {
        let harness = EditorHarness(text: Self.text)
        defer { harness.close() }
        harness.textView.setCarets(CaretSet([Caret(at: 2), Caret(at: 8), Caret(at: 13)]))
        click(harness, at: 4, modifiers: [])
        #expect(harness.textView.multiCarets == nil)
        #expect(harness.textView.selectedRange() == NSRange(location: 4, length: 0))
    }

    @Test func aDoubleOptionClickIsAppKitsOwn() {
        let harness = EditorHarness(text: Self.text)
        defer { harness.close() }
        harness.textView.setSelectedRange(NSRange(location: 2, length: 0))
        harness.textView.handleMouseDown(at: 8, modifiers: .option, clickCount: 2) {
            harness.textView.setSelectedRange(NSRange(location: 6, length: 4)) // AppKit selects the word.
        }
        #expect(harness.textView.multiCarets == nil)
        #expect(harness.textView.selectedRange() == NSRange(location: 6, length: 4))
    }

    @Test func anOptionDragRectangleBecomesTheCarets() {
        let harness = EditorHarness(text: Self.text)
        defer { harness.close() }
        harness.textView.setCarets(CaretSet([Caret(at: 0), Caret(at: 16)]))
        let ranges = [
            NSRange(location: 1, length: 2),
            NSRange(location: 7, length: 2),
            NSRange(location: 12, length: 2),
        ]
        var whileDragging: CaretSet?
        harness.textView.handleMouseDown(at: 1, modifiers: .option, clickCount: 1) {
            let values = ranges.map { NSValue(range: $0) }
            harness.textView.setSelectedRanges(values, affinity: .downstream, stillSelecting: true)
            whileDragging = harness.textView.multiCarets
            harness.textView.setSelectedRanges(values, affinity: .downstream, stillSelecting: false)
        }
        #expect(whileDragging == nil, "the old carets end when the drag starts; no carets while dragging")
        #expect(harness.textView.multiCarets?.ranges == ranges)
        #expect(harness.textView.selectedRanges.map(\.rangeValue) == [ranges[2]], "the last range is primary")
        harness.type("Z")
        #expect(harness.buffer.text == "aZha\nbZa\ngZma\n")
    }
}
