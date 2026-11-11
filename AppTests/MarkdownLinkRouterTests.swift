import Foundation
@testable import Kite
import Testing

/// `MarkdownLinkRouter`: local links open in Kite (inside the project only), web and mail links ask first, `#anchor`
/// scrolls, every other scheme does nothing.
struct MarkdownLinkRouterTests {
    private static let project = URL(filePath: "/work/kite-notes", directoryHint: .isDirectory)
    private static let document = project.appending(path: "docs/guide/README.md", directoryHint: .notDirectory)

    private static func target(_ link: String) throws -> MarkdownLinkTarget {
        try MarkdownLinkRouter.target(for: #require(URL(string: link)), document: document, project: project)
    }

    private static func file(_ path: String) -> MarkdownLinkTarget {
        .file(project.appending(path: path, directoryHint: .notDirectory).standardizedFileURL)
    }

    @Test func relativeLinksResolveFromTheDocumentsFolder() throws {
        #expect(try Self.target("setup.md") == Self.file("docs/guide/setup.md"))
        #expect(try Self.target("./setup.md#install") == Self.file("docs/guide/setup.md"))
        #expect(try Self.target("../CHANGELOG.md") == Self.file("docs/CHANGELOG.md"))
        #expect(try Self.target("my%20notes.md") == Self.file("docs/guide/my notes.md"))
    }

    @Test func rootedLinksResolveFromTheProjectFolder() throws {
        #expect(try Self.target("/Sources/App.swift") == Self.file("Sources/App.swift"))
    }

    @Test func fileURLsInsideTheProjectOpen() throws {
        #expect(try Self.target("file:///work/kite-notes/a.md") == Self.file("a.md"))
    }

    @Test func linksOutsideTheProjectDoNothing() throws {
        #expect(try Self.target("../../../outside.md") == .ignored)
        #expect(try Self.target("file:///etc/hosts") == .ignored)
        #expect(try Self.target("file:///work/kite-notes-other/a.md") == .ignored)
        #expect(try Self.target("/../escape.md") == .ignored)
    }

    @Test func webAndMailLinksAreExternal() throws {
        for link in [
            "https://example.org/docs",
            "http://example.org",
            "HTTPS://example.org",
            "mailto:team@example.org",
        ] {
            let url = try #require(URL(string: link))
            #expect(try Self.target(link) == .external(url), "\(link)")
        }
    }

    @Test func otherSchemesAndHostlessLinksDoNothing() throws {
        let links = [
            "javascript:alert(1)", "ftp://example.org/file", "data:text/html,hi", "vscode://open", "ssh://host",
            "https:///no-host", "mailto:", "//example.org/protocol-relative",
        ]
        for link in links {
            #expect(try Self.target(link) == .ignored, "\(link)")
        }
    }

    @Test func aFragmentAloneIsAnAnchor() throws {
        #expect(try Self.target("#getting-started") == .anchor("getting-started"))
        #expect(try Self.target("#") == .ignored)
    }
}
