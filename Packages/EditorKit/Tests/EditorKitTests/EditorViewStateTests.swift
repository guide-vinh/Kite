import AppKit
@testable import EditorKit
import Testing

/// Each buffer keeps the selection and scroll position of the editor that last showed it.
@MainActor
struct EditorViewStateTests {
    private static let longText = (1 ... 400).map { "line \($0)" }.joined(separator: "\n")
    private static let scrolledY: CGFloat = 900

    /// Scrolls down to `scrolledY` and returns the clip view's origin. The x origin stays where the scroll view puts
    /// it (the gutter is an overlaid ruler, so the clip view's content inset makes it negative).
    private func scrollDown(_ harness: EditorHarness) -> CGPoint {
        let clipView = harness.controller.scrollView.contentView
        harness.highlight()
        harness.layoutManager?.ensureLayout(for: harness.textView.textContainer ?? NSTextContainer())
        let origin = CGPoint(x: clipView.bounds.origin.x, y: Self.scrolledY)
        clipView.scroll(to: origin)
        harness.controller.scrollView.reflectScrolledClipView(clipView)
        return clipView.bounds.origin
    }

    @Test func leavingABufferForAnotherAndBackRestoresSelectionAndScroll() {
        let harness = EditorHarness(text: Self.longText)
        defer { harness.close() }
        let first = harness.buffer
        let top = harness.controller.scrollView.contentView.bounds.origin
        harness.textView.setSelectedRange(NSRange(location: 120, length: 7))
        let scrolled = scrollDown(harness)
        #expect(scrolled.y == Self.scrolledY)

        let second = EditorBuffer(text: "short")
        harness.controller.update(buffer: second, configuration: harness.controller.configuration)
        #expect(first.viewState == EditorViewState( // Stored from the leading edge: the gutter's inset added back.
            selectedRanges: [NSRange(location: 120, length: 7)], scrollOrigin: CGPoint(x: 0, y: scrolled.y)
        ))
        #expect(harness.textView.selectedRange() == NSRange(location: 0, length: 0), "a new buffer starts at the top")
        #expect(harness.controller.scrollView.contentView.bounds.origin == top)

        harness.controller.update(buffer: first, configuration: harness.controller.configuration)
        #expect(harness.textView.selectedRange() == NSRange(location: 120, length: 7))
        #expect(harness.controller.scrollView.contentView.bounds.origin == scrolled)
    }

    @Test func detachThenANewEditorRestoresTheState() {
        let harness = EditorHarness(text: Self.longText)
        harness.textView.setSelectedRange(NSRange(location: 300, length: 0))
        let scrolled = scrollDown(harness)
        let buffer = harness.buffer
        harness.close()
        #expect(buffer.viewState?.selectedRanges == [NSRange(location: 300, length: 0)])

        let controller = EditorController(buffer: buffer, configuration: TestPalette.configuration())
        let window = NSWindow(
            contentRect: NSRect(origin: .zero, size: EditorHarness.windowSize),
            styleMask: [.titled], backing: .buffered, defer: false
        )
        window.isReleasedWhenClosed = false
        window.contentView = controller.scrollView
        defer {
            controller.detach()
            window.close()
        }
        #expect(controller.textView.selectedRange() == NSRange(location: 300, length: 0))
        controller.updateHighlighting() // Before the first draw: the size is known, the pending scroll applies.
        #expect(controller.scrollView.contentView.bounds.origin.y == scrolled.y)
    }

    @Test func restoredSelectionIsClampedAfterTheTextShrank() {
        let harness = EditorHarness(text: Self.longText)
        defer { harness.close() }
        let first = harness.buffer
        harness.textView.setSelectedRanges(
            [NSValue(range: NSRange(location: 10, length: 5)), NSValue(range: NSRange(location: 2000, length: 50))],
            affinity: .downstream, stillSelecting: false
        )
        harness.controller.update(buffer: EditorBuffer(text: ""), configuration: harness.controller.configuration)
        first.replaceAll(with: "abc\ndefghijkl") // 13 characters
        harness.controller.update(buffer: first, configuration: harness.controller.configuration)
        let ranges = harness.textView.selectedRanges.map(\.rangeValue)
        #expect(ranges.allSatisfy { NSMaxRange($0) <= 13 })
        #expect(ranges.first == NSRange(location: 10, length: 3))
    }

    @Test func clampingKeepsACaretWhenNothingIsSelected() {
        let state = EditorViewState(selectedRanges: [], scrollOrigin: .zero)
        #expect(state.clampedRanges(toLength: 5) == [NSRange(location: 0, length: 0)])
        let past = EditorViewState(selectedRanges: [NSRange(location: 9, length: 4)], scrollOrigin: .zero)
        #expect(past.clampedRanges(toLength: 5) == [NSRange(location: 5, length: 0)])
    }
}
