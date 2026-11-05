@testable import TerminalCore
import Testing

/// `TerminalURLDetector` (brief T12 A2): schemes, end rules, trailing punctuation, brackets, limits, wraps.
struct URLDetectorTests {
    private typealias Input = ScreenInput
    private typealias Probe = BufferProbe

    private static func uris(_ text: String) -> [String] {
        TerminalURLDetector.urls(in: LinkInput.textCells(text)).map(\.uri)
    }

    @Test(arguments: [
        ("see https://example.com/a?b=1#c now", "https://example.com/a?b=1#c"),
        ("HTTP://EXAMPLE.COM", "HTTP://EXAMPLE.COM"),
        ("Https://x.y", "Https://x.y"),
        ("open file:///tmp/a.txt", "file:///tmp/a.txt"),
        ("<https://x.y/a>", "https://x.y/a"),
        ("\"https://x.y/q\"", "https://x.y/q"),
        ("`https://x.y/q`", "https://x.y/q"),
        ("https://x.y/a.", "https://x.y/a"),
        ("https://x.y/a,;:!?'", "https://x.y/a"),
        ("(https://x.y/a)", "https://x.y/a"),
        ("(see https://x.y/a).", "https://x.y/a"),
        ("https://en.wikipedia.org/wiki/Foo_(bar)", "https://en.wikipedia.org/wiki/Foo_(bar)"),
        ("(https://en.wikipedia.org/wiki/Foo_(bar))", "https://en.wikipedia.org/wiki/Foo_(bar)"),
        ("[https://x.y/[1]]", "https://x.y/[1]"),
        ("{https://x.y/}", "https://x.y/"),
        ("https://x.y/ü/é", "https://x.y/ü/é"),
    ])
    func detectsTheURL(text: String, uri: String) {
        #expect(Self.uris(text) == [uri])
    }

    @Test(arguments: [
        "javascript:alert(1)", "ssh://host", "x-man-page://ls", "data:text/html,hi", "https://", "https://.,;",
        "xhttp://a.b", "1https://a.b", "ahttp://a.b", "http:/a.b", "ftp://a.b", "",
    ])
    func detectsNothing(text: String) {
        #expect(Self.uris(text).isEmpty)
    }

    @Test func detectsSeveralURLsInOrder() {
        #expect(Self.uris("a https://x.y b http://z.w\tfile:///p") == ["https://x.y", "http://z.w", "file:///p"])
    }

    @Test func controlCharacterEndsTheURL() {
        #expect(Self.uris("https://x.y/a\u{7}b") == ["https://x.y/a"])
    }

    @Test func urlLongerThanTheLimitIsNotReported() {
        let scheme = "https://"
        let fits = scheme + String(repeating: "a", count: TerminalLimits.maxHyperlinkURIBytes - scheme.count)
        #expect(Self.uris(fits) == [fits])
        #expect(Self.uris(fits + "a").isEmpty)
        #expect(Self.uris(fits + "a https://x.y") == ["https://x.y"])
    }

    @Test func cellRangesFollowWideCharactersAndWraps() throws {
        // 6 columns: the second 中 does not fit in row 1's last column (wrap padding), so the URL covers row 0
        // columns 3..<6, row 1 columns 0..<5 and row 2 columns 0..<4.
        let emulator = Probe.emulator(columns: 6, rows: 4, Input.text("中 https://中/b"))
        let reader = Probe.reader(emulator)
        let urls = TerminalURLDetector.urls(around: 1, in: reader)
        let url = try #require(urls.first)
        #expect(urls.count == 1)
        #expect(url.uri == "https://中/b")
        #expect(url.cellRanges == [LinkInput.cells(0, 3, 6), LinkInput.cells(1, 0, 5), LinkInput.cells(2, 0, 4)])
    }

    @Test func outsideTheBufferFindsNothing() {
        let reader = Probe.reader(Probe.emulator(columns: 6, rows: 2, Input.text("https://x.y")))
        #expect(TerminalURLDetector.urls(around: 5, in: reader).isEmpty)
        #expect(TerminalURLDetector.urls(around: -1, in: reader).isEmpty)
    }

    @Test func detectionWindowIsBounded() {
        let limit = TerminalLimits.maxLinkDetectionRows
        let rows = limit * 2
        // One logical line `rows` rows long at 4 columns.
        let emulator = Probe.emulator(columns: 4, rows: rows, Input.text(String(repeating: "a", count: rows * 4 - 1)))
        let reader = Probe.reader(emulator)
        #expect(reader.linkDetectionWindow(around: 0, maxRows: limit) == 0 ..< limit)
        #expect(reader.linkDetectionWindow(around: rows - 1, maxRows: limit) == rows - 1 - limit / 2 ..< rows)
        #expect(reader.linkDetectionWindow(around: limit, maxRows: limit) == limit / 2 ..< limit / 2 + limit)
        #expect(limit == 128)
    }
}
