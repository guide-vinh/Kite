import Foundation
@testable import Kite
import Testing

/// `MarkdownImageResolver`: only images inside the project are local; anything with a scheme besides `file` is remote.
struct MarkdownImageResolverTests {
    private static let project = URL(filePath: "/work/kite-notes", directoryHint: .isDirectory)
    private static let document = project.appending(path: "docs/README.md", directoryHint: .notDirectory)

    private static func resolve(_ source: String) -> Result<URL, MarkdownImageProblem> {
        MarkdownImageResolver.resolve(source, document: document, project: project)
    }

    private static func local(_ path: String) -> Result<URL, MarkdownImageProblem> {
        .success(project.appending(path: path, directoryHint: .notDirectory).standardizedFileURL)
    }

    @Test func localImagesInsideTheProject() {
        #expect(Self.resolve("shots/main.png") == Self.local("docs/shots/main.png"))
        #expect(Self.resolve("../assets/logo.png") == Self.local("assets/logo.png"))
        #expect(Self.resolve("/assets/logo.png") == Self.local("assets/logo.png"))
        #expect(Self.resolve("shot one.png") == Self.local("docs/shot one.png"))
        #expect(Self.resolve("file:///work/kite-notes/a.png") == Self.local("a.png"))
    }

    @Test func remoteImagesAreNeverLocal() {
        let sources = [
            "https://example.org/badge.svg", "http://example.org/a.png", "data:image/png;base64,AAAA",
            "ftp://example.org/a.png", "//cdn.example.org/a.png",
        ]
        for source in sources {
            #expect(Self.resolve(source) == .failure(.remote), "\(source)")
        }
    }

    @Test func pathsLeavingTheProjectAreOutside() {
        #expect(Self.resolve("../../secret.png") == .failure(.outsideProject))
        #expect(Self.resolve("file:///Users/someone/picture.png") == .failure(.outsideProject))
    }
}
