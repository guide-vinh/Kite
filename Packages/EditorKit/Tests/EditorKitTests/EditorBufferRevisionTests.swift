import AppKit
@testable import EditorKit
import Observation
import Testing

/// `EditorBuffer.textRevision`: counts every text change, typed or replaced, and is observable (the Markdown preview
/// follows the text through it).
@MainActor
struct EditorBufferRevisionTests {
    @Test func typingUndoAndReplaceAllEachAdvanceTheRevision() {
        let harness = EditorHarness(text: "# Title")
        defer { harness.close() }
        #expect(harness.buffer.textRevision == 0)
        harness.textView.setSelectedRange(NSRange(location: 7, length: 0))
        harness.type("s")
        #expect(harness.buffer.textRevision == 1)
        harness.buffer.undoManager.undo()
        #expect(harness.buffer.textRevision == 2)
        harness.buffer.replaceAll(with: "# Other")
        #expect(harness.buffer.textRevision == 3)
    }

    @Test func attributeOnlyChangesDoNotAdvanceIt() {
        let buffer = EditorBuffer(text: "plain")
        buffer.applyBaseForeground(.textColor)
        #expect(buffer.textRevision == 0)
    }

    @Test func observersOfTheRevisionAreToldAboutAnEdit() async {
        let buffer = EditorBuffer(text: "a")
        let (changes, sink) = AsyncStream<Void>.makeStream()
        withObservationTracking {
            _ = buffer.textRevision
        } onChange: {
            sink.yield()
            sink.finish()
        }
        buffer.replaceAll(with: "b")
        var iterator = changes.makeAsyncIterator()
        #expect(await iterator.next() != nil)
    }
}
