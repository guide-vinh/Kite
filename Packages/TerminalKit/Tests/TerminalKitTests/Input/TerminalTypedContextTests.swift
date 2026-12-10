import Foundation
@testable import TerminalKit
import Testing

/// BASICS3 T21: the typed text an input method may read back (`TerminalTypedContext`).
struct TerminalTypedContextTests {
    @Test func keepsOnlyTheLastUnits() {
        var context = TerminalTypedContext()
        context.append(String(repeating: "a", count: TerminalTypedContext.maximumUnits))
        context.append("bc")
        #expect(context.text.utf16.count == TerminalTypedContext.maximumUnits)
        #expect(context.text.hasSuffix("bc"))
    }

    @Test func substringIsTheOverlapWithTheTypedText() {
        var context = TerminalTypedContext()
        context.append("việt")
        let part = context.substring(for: NSRange(location: 8, length: 2), endingAt: 10)
        #expect(part?.text == "ệt")
        #expect(part?.range == NSRange(location: 8, length: 2))
        #expect(context.substring(for: NSRange(location: 0, length: 6), endingAt: 10) == nil)
        #expect(context.substring(for: NSRange(location: NSNotFound, length: 0), endingAt: 10) == nil)
    }

    @Test func deleteAndForget() {
        var context = TerminalTypedContext()
        context.append("ab")
        context.deleteBackward()
        #expect(context.text == "a")
        context.forget()
        #expect(context.text.isEmpty)
    }

    @Test func documentPadsWhatWasSentBeforeTheKnownText() {
        var context = TerminalTypedContext()
        context.append("tiê")
        #expect(context.document(endingAt: 3) == "tiê")
        #expect(context.document(endingAt: 5) == "  tiê")
        #expect(context.document(endingAt: 0) == "tiê")
    }
}
