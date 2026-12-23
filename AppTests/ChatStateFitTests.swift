import AppKit
import CoreKit
@testable import Kite
import SwiftUI
import Testing

/// The Chat composer stays inside a short pane while an empty state shows above it and an image waits (TREEMOVE B3a,
/// h2-chat, hosted run 50473986852: the "conversation's file isn't there" text pushed the message field out of the
/// window, so nothing could be typed or dropped there).
@MainActor
struct ChatStateFitTests {
    /// The pane of a 1024 × 674 window with the panel at its default height.
    private static let pane = NSSize(width: 335, height: 264)

    @Test(arguments: ["en", "vi"])
    func theMessageFieldStaysInAShortPaneWithAnImageWaiting(locale: String) async throws {
        let fixture = ChatViewModelFixture(location: .transcriptMissing(ChatViewModelFixture.match))
        await fixture.chat.open(for: fixture.source).value
        fixture.chat.refresh(facts: AgentSessionFacts(status: .idle))
        #expect(fixture.chat.state == .transcriptMissing)
        let composer = ChatComposerViewModel(actions: .init(
            insert: { _ in .pasted }, press: { _ in true }, sleep: { _ in },
            saveImage: { _, _ in URL(filePath: "/tmp/unused.png") }
        ))
        _ = composer.take(.images([
            ChatImageAttachment(source: .file(URL(filePath: "/Users/sample/gauge.webp")), thumbnail: nil),
        ]))
        let view = ChatView(chat: fixture.chat, codeFont: .body, showTerminal: {}, composer: composer)
            .environment(\.palette, Palette(theme: .kiteSky))
            .environment(\.locale, Locale(identifier: locale))
        let hosting = NSHostingView(rootView: view)
        hosting.frame = NSRect(origin: .zero, size: Self.pane)
        hosting.layoutSubtreeIfNeeded()
        let field = try #require(Self.composerField(under: hosting))
        let frame = field.convert(field.bounds, to: hosting)
        #expect(hosting.bounds.contains(frame), "\(locale): \(frame) in \(hosting.bounds)")
        fixture.chat.close()
        composer.close()
    }

    private static func composerField(under view: NSView) -> ChatComposerNSTextView? {
        if let field = view as? ChatComposerNSTextView {
            return field
        }
        return view.subviews.lazy.compactMap { composerField(under: $0) }.first
    }
}
