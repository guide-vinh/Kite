import CoreKit
import Testing

struct ChatTranscriptDeltaTests {
    @Test func anEmptyDeltaChangesNothing() {
        #expect(ChatTranscriptDelta().isEmpty)
        #expect(!ChatTranscriptDelta(reset: true).isEmpty, "a reset to no items clears the list")
        #expect(!ChatTranscriptDelta(title: "t").isEmpty)
        #expect(!ChatTranscriptDelta(removed: ["a"]).isEmpty)
        let item = ChatItem(id: "a", kind: .assistantText(markdown: "x"))
        #expect(!ChatTranscriptDelta(updated: [item]).isEmpty)
        #expect(ChatTranscriptDelta(truncatedBeforeOffset: 4).isEmpty, "the offset alone comes with a reset")
    }
}
