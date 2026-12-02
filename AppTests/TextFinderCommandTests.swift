import AppKit
@testable import Kite
import SwiftUI
import Testing

/// Edit > Find… reaches the real editor through the responder chain and shows its find bar.
@MainActor
struct TextFinderCommandTests {
    @Test func showsTheFindBarOfTheFocusedEditor() async throws {
        let fixture = EditorFixture()
        _ = try await fixture.openFile()
        let hosted = try fixture.hostedEditor()
        defer { hosted.close() }
        hosted.window.makeKeyAndOrderFront(nil)
        #expect(hosted.window.makeFirstResponder(hosted.textView))
        let scrollView = try #require(hosted.textView.enclosingScrollView)
        #expect(!scrollView.isFindBarVisible)

        #expect(TextFinderCommand.showFindInterface(in: hosted.window))

        #expect(scrollView.isFindBarVisible)
    }

    /// Find Next, Find Previous and Use Selection for Find send their own `NSTextFinder.Action` as the sender's tag.
    @Test(arguments: [NSTextFinder.Action.nextMatch, .previousMatch, .setSearchString, .showFindInterface])
    func sendsTheActionTagToTheFirstResponder(action: NSTextFinder.Action) throws {
        let recorder = TextFinderActionRecorder(frame: NSRect(origin: .zero, size: HostedEditor.size))
        let window = PlainWindowFactory.makeWindow(size: HostedEditor.size) // The recorder is an AppKit subview.
        defer { window.close() }
        try #require(window.contentView).addSubview(recorder)
        #expect(window.makeFirstResponder(recorder))

        #expect(TextFinderCommand.perform(action, in: window))

        #expect(recorder.receivedTags == [action.rawValue])
    }

    /// Find Next and Use Selection for Find reach the real editor: the selection becomes the find string and the
    /// next match is selected.
    @Test func useSelectionThenFindNextSelectsTheNextMatch() async throws {
        let fixture = EditorFixture()
        _ = try await fixture.openFile("let a = 1\nlet b = 2\n")
        let hosted = try fixture.hostedEditor()
        defer { hosted.close() }
        hosted.window.makeKeyAndOrderFront(nil)
        #expect(hosted.window.makeFirstResponder(hosted.textView))
        hosted.textView.setSelectedRange(NSRange(location: 0, length: 3))

        #expect(TextFinderCommand.perform(.setSearchString, in: hosted.window))
        #expect(TextFinderCommand.perform(.nextMatch, in: hosted.window))

        #expect(hosted.textView.selectedRange() == NSRange(location: 10, length: 3))
    }

    @Test func doesNothingWithoutAnEditor() {
        let window = HostingWindowFactory.makeWindow(with: EmptyView(), size: HostedEditor.size)
        defer { window.close() }
        window.makeKeyAndOrderFront(nil)
        window.makeFirstResponder(nil)
        #expect(!TextFinderCommand.showFindInterface(in: window))
    }
}
