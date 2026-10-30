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

    @Test func doesNothingWithoutAnEditor() {
        let window = HostingWindowFactory.makeWindow(with: EmptyView(), size: HostedEditor.size)
        defer { window.close() }
        window.makeKeyAndOrderFront(nil)
        window.makeFirstResponder(nil)
        #expect(!TextFinderCommand.showFindInterface(in: window))
    }
}
