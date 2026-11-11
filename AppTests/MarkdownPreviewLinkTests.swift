import Foundation
@testable import Kite
import Testing

/// Clicking links in the Markdown preview: a project file opens in Kite, web and mail links ask first and open only on
/// Open, Cancel opens nothing, other schemes and outside files do nothing, `#anchor` asks the preview to scroll.
@MainActor
struct MarkdownPreviewLinkTests {
    private static func preview() async throws -> (MarkdownPreviewFixture, MarkdownPreviewViewModel) {
        let fixture = MarkdownPreviewFixture()
        _ = try await fixture.open("[guide](guide.md)")
        return (fixture, fixture.makePreview())
    }

    @Test func aLocalFileOpensInKite() async throws {
        let (fixture, preview) = try await Self.preview()
        try await preview.linkClicked(#require(URL(string: "guide.md")))?.value
        let expected = MarkdownPreviewFixture.project.appending(path: "docs/guide.md", directoryHint: .notDirectory)
        #expect(fixture.openedFiles.values == [expected.standardizedFileURL])
        #expect(preview.externalLinkPrompt == nil)
        #expect(fixture.externalURLs.opened.isEmpty)
    }

    @Test func anExternalLinkAsksThenOpensOnOpen() async throws {
        let (fixture, preview) = try await Self.preview()
        let url = try #require(URL(string: "https://example.org/docs"))
        preview.linkClicked(url)
        #expect(preview.externalLinkPrompt == ExternalLinkPrompt(url: url))
        #expect(fixture.externalURLs.opened.isEmpty, "nothing opens before the answer")
        preview.confirmExternalLink()
        #expect(fixture.externalURLs.opened == [url])
        #expect(preview.externalLinkPrompt == nil)
    }

    @Test func cancelOpensNothing() async throws {
        let (fixture, preview) = try await Self.preview()
        try preview.linkClicked(#require(URL(string: "mailto:team@example.org")))
        #expect(preview.externalLinkPrompt != nil)
        preview.cancelExternalLink()
        #expect(preview.externalLinkPrompt == nil)
        preview.confirmExternalLink() // A late Open after Cancel does nothing either.
        #expect(fixture.externalURLs.opened.isEmpty)
        #expect(fixture.openedFiles.values.isEmpty)
    }

    @Test func otherSchemesAndOutsideFilesDoNothing() async throws {
        let (fixture, preview) = try await Self.preview()
        for link in ["javascript:alert(1)", "ftp://example.org/a", "../../../outside.md", "file:///etc/hosts"] {
            #expect(try preview.linkClicked(#require(URL(string: link))) == nil)
        }
        #expect(preview.externalLinkPrompt == nil)
        #expect(fixture.externalURLs.opened.isEmpty)
        #expect(fixture.openedFiles.values.isEmpty)
    }

    @Test func anAnchorAsksThePreviewToScroll() async throws {
        let (_, preview) = try await Self.preview()
        try preview.linkClicked(#require(URL(string: "#Getting-Started")))
        #expect(preview.scrollRequest == "getting-started")
    }

    @Test func aSymbolicLinkLeavingTheProjectOpensNothing() async throws {
        let root = FileManager.default.temporaryDirectory
            .appending(path: "KitePreviewLinkTests-\(UUID().uuidString)", directoryHint: .isDirectory)
        defer {
            // Best-effort cleanup of the temporary folder; a failure must not hide the test's result.
            try? FileManager.default.removeItem(at: root)
        }
        let project = root.appending(path: "project", directoryHint: .isDirectory)
        let outside = root.appending(path: "outside", directoryHint: .isDirectory)
        try FileManager.default.createDirectory(at: project, withIntermediateDirectories: true)
        try FileManager.default.createDirectory(at: outside, withIntermediateDirectories: true)
        try Data("# Secret\n".utf8).write(to: outside.appending(path: "secret.md"))
        try Data("# Inside\n".utf8).write(to: project.appending(path: "inside.md"))
        try FileManager.default.createSymbolicLink(
            at: project.appending(path: "secret.md"), withDestinationURL: outside.appending(path: "secret.md")
        )
        let fixture = MarkdownPreviewFixture()
        _ = try await fixture.open("text", at: project.appending(path: "README.md", directoryHint: .notDirectory))
        let preview = fixture.makePreview(project: project)
        try await preview.linkClicked(#require(URL(string: "secret.md")))?.value
        #expect(fixture.openedFiles.values.isEmpty)
        try await preview.linkClicked(#require(URL(string: "inside.md")))?.value
        #expect(fixture.openedFiles.values == [project.appending(path: "inside.md").standardizedFileURL])
    }
}
