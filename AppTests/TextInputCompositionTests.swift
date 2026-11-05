import AppKit
@testable import Kite
import Testing

/// Esc belongs to the input method while it composes text (marked text): the tool windows then leave the key alone.
@MainActor
struct TextInputCompositionTests {
    @Test func markedTextInATextViewIsAComposition() {
        let textView = NSTextView(frame: NSRect(x: 0, y: 0, width: 100, height: 20))
        #expect(!TextInputComposition.isComposing(in: textView))
        textView.setMarkedText("a", selectedRange: NSRange(location: 1, length: 0), replacementRange: NSRange())
        #expect(TextInputComposition.isComposing(in: textView))
        textView.unmarkText()
        #expect(!TextInputComposition.isComposing(in: textView))
    }

    @Test func respondersThatTakeNoTextNeverCompose() {
        #expect(!TextInputComposition.isComposing(in: nil))
        #expect(!TextInputComposition.isComposing(in: NSView()))
    }
}
