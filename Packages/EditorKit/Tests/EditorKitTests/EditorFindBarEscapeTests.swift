import AppKit
@testable import EditorKit
import Testing

/// FIXBASICS (BASICS2 bug 6): Find, Return, then Escape closes the find bar and gives the keyboard back to the editor,
/// with the found match still selected (as TextEdit and Xcode do), even with another text view in the window (the
/// terminal) that AppKit could pick from the key view loop.
@MainActor
@Suite(.findPasteboard)
struct EditorFindBarEscapeTests {
    private static let barOpening: Duration = .milliseconds(300)
    private static let otherFrame = NSRect(x: 0, y: 0, width: 400, height: 100)

    @Test func escapeInTheFindBarReturnsToTheEditorWithTheMatchSelected() async throws {
        let pasteboard = NSPasteboard(name: .find)
        let saved = pasteboard.string(forType: .string)
        defer {
            pasteboard.clearContents()
            pasteboard.setString(saved ?? "", forType: .string)
        }
        pasteboard.clearContents()
        pasteboard.setString("cat", forType: .string)
        let harness = EditorHarness(text: "alpha\ndog two\ncat three\n")
        defer { harness.close() }
        let other = NSTextView(frame: Self.otherFrame)
        let content = NSView(frame: NSRect(origin: .zero, size: EditorHarness.windowSize))
        harness.controller.scrollView.frame = content.bounds
        content.addSubview(other)
        content.addSubview(harness.controller.scrollView)
        harness.window.contentView = content
        TestWindowScreen.orderFront(harness.window)
        harness.window.makeFirstResponder(harness.textView)
        perform(.showFindInterface, in: harness)
        try await Task.sleep(for: Self.barOpening)
        try #require(harness.controller.scrollView.isFindBarVisible)
        let match = NSRange(location: 14, length: 3) // "cat", as Return in the bar selects it.
        harness.textView.setSelectedRange(match)
        let field = try #require(harness.window.firstResponder as? NSView)
        try #require(field !== harness.textView && field.isDescendant(of: harness.controller.scrollView))

        let escaped = harness.window.firstResponder?.tryToPerform(#selector(NSResponder.cancelOperation(_:)), with: nil)
        try #require(escaped == true)
        try await Task.sleep(for: Self.barOpening)

        #expect(!harness.controller.scrollView.isFindBarVisible)
        #expect(harness.window.firstResponder === harness.textView)
        #expect(harness.textView.selectedRange() == match)
    }

    private func perform(_ action: NSTextFinder.Action, in harness: EditorHarness) {
        let item = NSMenuItem()
        item.tag = action.rawValue
        harness.textView.performTextFinderAction(item)
    }
}
