import EditorKit
import Foundation
@testable import Kite
import Testing

/// `MarkdownPreviewViewModel`: renders at once when made, follows the buffer with one debounced parse per pause, parses
/// off the main thread, shows a notice over the size limit and stops when turned off.
@MainActor
struct MarkdownPreviewViewModelTests {
    @Test func rendersTheOpenDocumentAtOnce() async throws {
        let fixture = MarkdownPreviewFixture()
        _ = try await fixture.open("# Kite Notes\n\nHello *there*.")
        let preview = fixture.makePreview()
        await preview.renderTask?.value
        #expect(preview.content == .blocks([
            .heading(level: 1, text: "Kite Notes", anchor: "kite-notes"), .paragraph("Hello *there*."),
        ]))
        #expect(await fixture.sleeper.durations.isEmpty, "the first render is not debounced")
    }

    @Test func editsAreDebouncedIntoOneParse() async throws {
        let fixture = MarkdownPreviewFixture()
        let document = try await fixture.open("# One")
        let preview = fixture.makePreview()
        await preview.renderTask?.value
        for (count, text) in ["# Two", "# Three", "# Four"].enumerated() {
            document.buffer.replaceAll(with: text)
            #expect(await waitUntil { await fixture.sleeper.durations.count == count + 1 })
        }
        #expect(
            preview.content == .blocks([.heading(level: 1, text: "One", anchor: "one")]),
            "nothing before the pause"
        )
        let four = MarkdownPreviewContent.blocks([.heading(level: 1, text: "Four", anchor: "four")])
        #expect(await waitUntil {
            await fixture.sleeper.advance() // The pause passes (again, until the newest render has waited).
            return preview.content == four
        })
        #expect(fixture.parseCalls.map(\.text) == ["# One", "# Four"])
        let durations = await fixture.sleeper.durations
        #expect(durations == Array(repeating: Timing.markdownPreviewDebounce, count: 3))
    }

    @Test func parsingRunsOffTheMainThread() async throws {
        let fixture = MarkdownPreviewFixture()
        _ = try await fixture.open("- item")
        let preview = fixture.makePreview()
        await preview.renderTask?.value
        #expect(fixture.parseCalls == [MarkdownPreviewFixture.ParseCall(text: "- item", onMainThread: false)])
    }

    @Test func overTheSizeLimitShowsTheNoticeAndDoesNotParse() async throws {
        let fixture = MarkdownPreviewFixture()
        let text = String(repeating: "a", count: Limits.maxMarkdownPreviewSize + 1)
        _ = try await fixture.open(text)
        let preview = fixture.makePreview()
        await preview.renderTask?.value
        #expect(preview.content == .tooLarge)
        #expect(fixture.parseCalls.isEmpty)
    }

    @Test func exactlyAtTheLimitIsPreviewed() async throws {
        let fixture = MarkdownPreviewFixture()
        _ = try await fixture.open(String(repeating: "a", count: Limits.maxMarkdownPreviewSize))
        let preview = fixture.makePreview()
        await preview.renderTask?.value
        #expect(preview.content != .tooLarge)
        #expect(fixture.parseCalls.count == 1)
    }

    @Test func aStoppedPreviewIgnoresEdits() async throws {
        let fixture = MarkdownPreviewFixture()
        let document = try await fixture.open("# One")
        let preview = fixture.makePreview()
        await preview.renderTask?.value
        preview.stop()
        document.buffer.replaceAll(with: "# Two")
        try await Task.sleep(for: .milliseconds(50))
        #expect(await fixture.sleeper.pendingCount == 0)
        #expect(fixture.parseCalls.count == 1)
    }

    @Test func aTabLoadedLaterRendersOnceItsDocumentArrives() async throws {
        let fixture = MarkdownPreviewFixture()
        let preview = fixture.makePreview()
        await preview.renderTask?.value
        #expect(preview.content == .waiting)
        _ = try await fixture.open("Body")
        #expect(await waitUntil { preview.content == .blocks([.paragraph("Body")]) })
        #expect(await fixture.sleeper.durations.isEmpty, "the first text is shown without the debounce")
    }

    @Test func theRenderCarriesTheParsedInlineTextSoViewsDoNotParse() async throws {
        let fixture = MarkdownPreviewFixture()
        _ = try await fixture.open("# A *b*\n\n- item `c`\n\n| h |\n|---|\n| **d** |\n")
        let preview = fixture.makePreview()
        await preview.renderTask?.value
        guard case let .blocks(_, inline) = preview.content else {
            Issue.record("not rendered: \(preview.content)")
            return
        }
        let heading = inline.text("A *b*")
        #expect(String(heading.characters) == "A b")
        #expect(heading.runs.contains { $0.inlinePresentationIntent?.contains(.emphasized) == true })
        let item = inline.text("item `c`")
        #expect(String(item.characters) == "item c")
        #expect(item.runs.contains { $0.inlinePresentationIntent?.contains(.code) == true })
        #expect(String(inline.text("**d**").characters) == "d")
        #expect(preview.content.inlineText("*not in it*") == AttributedString("*not in it*"))
    }
}
