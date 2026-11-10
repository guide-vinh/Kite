import CoreKit
import EditorKit
import Foundation
@testable import Kite
import Testing

/// Images in the Markdown preview: a local image inside the project is decoded (within the Markdown image limits, off
/// the main thread) and shown; remote images and images outside the project, also through a symbolic link, are never
/// handed to the loader.
@MainActor
struct MarkdownPreviewImageTests {
    @Test func aLocalImageInsideTheProjectIsShown() async throws {
        let fixture = MarkdownPreviewFixture()
        _ = try await fixture.open("![Logo](assets/logo.png)")
        let file = MarkdownPreviewFixture.project.appending(path: "docs/assets/logo.png", directoryHint: .notDirectory)
        try fixture.images.setImage(width: 40, height: 20, fileSize: 900, for: file)
        let preview = fixture.makePreview()
        let image = MarkdownImage(alt: "Logo", source: "assets/logo.png")
        await preview.loadImage(image)
        guard case let .loaded(decoded) = preview.state(of: image) else {
            Issue.record("expected the image, got \(preview.state(of: image))")
            return
        }
        #expect(decoded.pixelWidth == 40)
        #expect(fixture.images.calls == [
            FakeImageFileLoader.Call(url: file.standardizedFileURL, limits: Limits.markdownImages, onMainThread: false),
        ])
    }

    @Test func remoteAndOutsideImagesAreNeverLoaded() async throws {
        let fixture = MarkdownPreviewFixture()
        _ = try await fixture.open("text")
        let preview = fixture.makePreview()
        let remote = MarkdownImage(alt: "Build", source: "https://example.invalid/badge.svg")
        let outside = MarkdownImage(alt: "Secret", source: "../../../elsewhere/secret.png")
        await preview.loadImage(remote)
        await preview.loadImage(outside)
        #expect(preview.state(of: remote) == .notLoaded(.remote))
        #expect(preview.state(of: outside) == .notLoaded(.outsideProject))
        #expect(fixture.images.calls.isEmpty)
    }

    @Test func undecodableAndTooLargeImagesShowTheirReason() async throws {
        let fixture = MarkdownPreviewFixture()
        _ = try await fixture.open("text")
        let folder = MarkdownPreviewFixture.project.appending(path: "docs", directoryHint: .isDirectory)
        fixture.images.setResult(.tooLarge, for: folder.appending(path: "huge.png", directoryHint: .notDirectory))
        let preview = fixture.makePreview()
        let huge = MarkdownImage(alt: "", source: "huge.png")
        let missing = MarkdownImage(alt: "", source: "missing.png")
        await preview.loadImage(huge)
        await preview.loadImage(missing)
        #expect(preview.state(of: huge) == .notLoaded(.tooLarge))
        #expect(preview.state(of: missing) == .notLoaded(.unreadable))
    }

    @Test func aSymbolicLinkLeavingTheProjectIsNotLoaded() async throws {
        let root = FileManager.default.temporaryDirectory
            .appending(path: "KitePreviewTests-\(UUID().uuidString)", directoryHint: .isDirectory)
        defer {
            // Best-effort cleanup of the temporary folder; a failure must not hide the test's result.
            try? FileManager.default.removeItem(at: root)
        }
        let project = root.appending(path: "project", directoryHint: .isDirectory)
        let outside = root.appending(path: "outside", directoryHint: .isDirectory)
        try FileManager.default.createDirectory(at: project, withIntermediateDirectories: true)
        try FileManager.default.createDirectory(at: outside, withIntermediateDirectories: true)
        try Data([0x89, 0x50]).write(to: outside.appending(path: "photo.png"))
        try FileManager.default.createSymbolicLink(
            at: project.appending(path: "photo.png"), withDestinationURL: outside.appending(path: "photo.png")
        )
        let fixture = MarkdownPreviewFixture()
        _ = try await fixture.open("text", at: project.appending(path: "README.md", directoryHint: .notDirectory))
        let preview = fixture.makePreview(project: project)
        let image = MarkdownImage(alt: "Photo", source: "photo.png")
        await preview.loadImage(image)
        #expect(preview.state(of: image) == .notLoaded(.outsideProject))
        #expect(fixture.images.calls.isEmpty)
    }

    @Test func eachImageIsLoadedOnce() async throws {
        let fixture = MarkdownPreviewFixture()
        _ = try await fixture.open("text")
        let preview = fixture.makePreview()
        let image = MarkdownImage(alt: "", source: "a.png")
        await preview.loadImage(image)
        await preview.loadImage(image)
        #expect(fixture.images.calls.count == 1)
    }
}
