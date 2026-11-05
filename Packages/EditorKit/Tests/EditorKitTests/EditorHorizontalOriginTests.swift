import AppKit
@testable import EditorKit
import Testing

/// The gutter is an overlaid ruler, so the clip view's leftmost origin is `-contentInsets.left`. A scroll origin the
/// editor restores or sets must never put the text's first columns under the gutter (brief 27 Piece C-F1: a state
/// stored before the editor had its size, x = 0, was replayed unconstrained and hid ~4 characters of every line).
@MainActor
struct EditorHorizontalOriginTests {
    private static let text = (1 ... 40).map { "line \($0)" }.joined(separator: "\n")

    /// The leftmost origin the clip view allows (the gutter's width, negated).
    private func leadingEdge(_ harness: EditorHarness) -> CGFloat {
        -harness.controller.scrollView.contentView.contentInsets.left
    }

    private func originX(_ harness: EditorHarness) -> CGFloat {
        harness.controller.scrollView.contentView.bounds.origin.x
    }

    @Test func aStateStoredBeforeLayoutDoesNotHideTheFirstColumns() {
        let harness = EditorHarness(text: Self.text)
        defer { harness.close() }
        harness.highlight()
        #expect(leadingEdge(harness) < 0, "the gutter overlays the clip view")
        let stored = EditorBuffer(text: Self.text)
        stored.viewState = EditorViewState(selectedRanges: [NSRange(location: 0, length: 0)], scrollOrigin: .zero)

        harness.controller.update(buffer: stored, configuration: harness.controller.configuration)

        #expect(originX(harness) == leadingEdge(harness))
    }

    @Test func aNewBufferStartsAtTheLeadingEdge() {
        let harness = EditorHarness(text: Self.text)
        defer { harness.close() }
        harness.highlight()

        harness.controller.update(buffer: EditorBuffer(text: "short"), configuration: harness.controller.configuration)

        #expect(originX(harness) == leadingEdge(harness))
    }

    @Test func anExternalReloadKeepsTheLeadingEdge() {
        let harness = EditorHarness(text: Self.text)
        defer { harness.close() }
        harness.highlight()

        harness.buffer.replaceAll(with: Self.text + "\nmore")

        #expect(originX(harness) == leadingEdge(harness))
    }

    @Test func anAllowedHorizontalScrollIsKept() {
        let harness = EditorHarness(text: String(repeating: "x", count: 400))
        defer { harness.close() }
        harness.highlight()
        let clipView = harness.controller.scrollView.contentView
        let scrolled = NSPoint(x: 120, y: 0)

        clipView.scroll(toLeadingOrigin: scrolled)

        #expect(clipView.leadingOrigin == scrolled, "the long line makes the text wider than the clip view")
    }

    /// The C-F1 case where the text is wider than the viewport (the minimum window): a raw x = 0 is a legal origin
    /// there (scrolled right by the gutter's width), so a state stored before layout (x = 0, no inset yet) restores
    /// the leading edge only because stored origins are leading-edge based.
    @Test func aStateStoredBeforeLayoutRestoresTheLeadingEdgeOfAWideText() {
        let stored = EditorBuffer(text: String(repeating: "x", count: 400))
        stored.viewState = EditorViewState(selectedRanges: [NSRange(location: 0, length: 0)], scrollOrigin: .zero)
        // A new editor with no size yet keeps the stored origin pending until its first draw, after layout.
        let controller = EditorController(buffer: stored, configuration: TestPalette.configuration())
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
        window.layoutIfNeeded()

        controller.updateHighlighting() // What the first draw does: applies the pending origin.

        let clipView = controller.scrollView.contentView
        #expect(controller.textView.frame.width > clipView.bounds.width, "x = 0 is a legal origin")
        #expect(clipView.contentInsets.left > 0)
        #expect(clipView.bounds.origin.x == -clipView.contentInsets.left)
    }
}
