import Foundation
import TerminalCore
import Testing

/// `HyperlinkOpenPolicy` (TE-SEC-03, ADR 0032, DECISIONS Q5; brief T7 round B item 3).
struct HyperlinkOpenPolicyTests {
    private static let root = "/Users/dev/project"
    private static let hosts = ["Kite-Mac.local"]

    private static func decide(_ uri: String, click: Bool = true, root: String? = root) -> HyperlinkOpenDecision {
        HyperlinkOpenPolicy.decide(uri: uri, isCommandClick: click, projectRoot: root, localHostNames: hosts)
    }

    @Test func plainClickNeverOpens() {
        #expect(Self.decide("https://example.com/", click: false) == .ignore(.notCommandClick))
        #expect(Self.decide("file:///Users/dev/project/a.swift", click: false) == .ignore(.notCommandClick))
    }

    @Test(arguments: ["https://example.com/a?b=c#d", "http://example.com", "HTTPS://EXAMPLE.COM/", "hTtP://x.y"])
    func webLinksOpen(uri: String) throws {
        let url = try #require(URL(string: uri))
        #expect(Self.decide(uri) == .openWeb(url))
    }

    @Test(arguments: ["https:///path", "http:", "https:"])
    func webLinksWithoutHostAreIgnored(uri: String) {
        let decision = Self.decide(uri)
        #expect(decision == .ignore(.host) || decision == .ignore(.malformed))
        #expect(decision != .ignore(.scheme))
    }

    @Test(arguments: [
        "javascript:alert(1)", "data:text/html,<b>x</b>", "ssh://host", "x-man-page://ls", "vscode://file/a",
        "ftp://example.com/", "mailto:a@example.com", "x-apple.systempreferences:", "fileX:///a",
    ])
    func otherSchemesAreIgnored(uri: String) {
        #expect(Self.decide(uri) == .ignore(.scheme))
    }

    @Test(arguments: [
        "https://example.com/a b",
        "https://exa\u{200B}mple.com/",
        "https://x/\u{1B}",
        "https://x/\t",
        ""
    ])
    func whitespaceControlAndFormatCharactersAreIgnored(uri: String) {
        #expect(Self.decide(uri) == .ignore(.characters))
    }

    @Test func linkOverTheLimitIsTooLong() {
        let atLimit = "https://x/" + String(repeating: "a", count: TerminalLimits.maxHyperlinkURIBytes - 10)
        #expect(Self.decide(atLimit) != .ignore(.tooLong))
        #expect(Self.decide(atLimit + "a") == .ignore(.tooLong))
    }

    @Test(arguments: ["no scheme", "://x", "https://[::1", "%"])
    func unparsableLinksAreMalformedOrCharacters(uri: String) {
        let decision = Self.decide(uri)
        #expect(decision == .ignore(.malformed) || decision == .ignore(.characters))
    }

    @Test func idnHostIsDecidedWithoutAnError() {
        // URLComponents either accepts the non-ASCII host (opened as a web link) or rejects it (malformed); it is
        // never treated as a file or another scheme.
        let decision = Self.decide("https://bücher.example/")
        switch decision {
        case .openWeb, .ignore(.malformed): break
        default: Issue.record("unexpected decision \(decision)")
        }
    }

    @Test(arguments: [
        ("file:///Users/dev/project/Sources/a.swift", "/Users/dev/project/Sources/a.swift"),
        ("FILE://LOCALHOST/Users/dev/project/a%20b.txt", "/Users/dev/project/a b.txt"),
        ("file://kite-mac.local/Users/dev/project/./x/../y", "/Users/dev/project/y"),
        ("file:///Users/dev/project", "/Users/dev/project"),
        ("file:/Users/dev/project/z", "/Users/dev/project/z"),
    ])
    func localFilesInsideTheProjectOpenInTheEditor(uri: String, path: String) {
        #expect(Self.decide(uri) == .openInEditor(path: path))
    }

    @Test(arguments: [
        ("file:///Users/dev/project/../secret", "/Users/dev/secret"),
        ("file:///Users/dev/project/../../../../../etc/passwd", "/etc/passwd"),
        ("file:///Users/dev/projectX/a", "/Users/dev/projectX/a"),
        ("file:///Users/dev/proj", "/Users/dev/proj"),
        ("file:///etc/hosts", "/etc/hosts"),
    ])
    func localFilesOutsideTheProjectAreRevealed(uri: String, path: String) {
        #expect(Self.decide(uri) == .revealInFinder(path: path))
    }

    @Test func withoutAProjectRootFilesAreRevealed() {
        #expect(Self.decide("file:///Users/dev/project/a", root: nil) == .revealInFinder(path: "/Users/dev/project/a"))
    }

    @Test func projectRootIsStandardizedToo() {
        let decision = Self.decide("file:///Users/dev/project/a", root: "/Users/dev/./project/")
        #expect(decision == .openInEditor(path: "/Users/dev/project/a"))
    }

    @Test(arguments: ["file://evil.example/etc/passwd", "file://localhost.evil/a", "file://kite-mac/a"])
    func filesOnOtherHostsAreIgnored(uri: String) {
        #expect(Self.decide(uri) == .ignore(.host))
    }

    @Test(arguments: ["file:relative/path", "file:///a/%FF", "file:///a/%00", "file:///a/%C2%85"])
    func badFilePathsAreIgnored(uri: String) {
        #expect(Self.decide(uri) == .ignore(.path))
    }

    @Test(arguments: ["file:///a/%ZZ", "file:///a/%2", "https://x/%G1", "https://x/%"])
    func malformedPercentEscapesAreMalformed(uri: String) {
        #expect(Self.decide(uri) == .ignore(.malformed))
    }
}
