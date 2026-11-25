@testable import TerminalCore
import Testing

/// G11 (FR-TERM-100): `TerminalImagePathDetector` finds the image paths agents print, for every case of the brief's
/// step 1 (absolute outside the project, `~/`, project-relative, spaces with and without quotes, soft wraps, quotes,
/// backticks, `:` and `)` after it, several in one block), with the right cells, and leaves URLs, `a.png:12`,
/// `a.png.bak` and non-image files alone.
struct ImagePathDetectorTests {
    private static func candidates(_ text: String) -> [[String]] {
        TerminalImagePathDetector.paths(in: LinkInput.textCells(text)).map(\.paths)
    }

    @Test(arguments: [
        ("Saved /private/tmp/kite/shot.png", ["/private/tmp/kite/shot.png"]),
        ("Saved /Users/sample/Pictures/a.jpg", ["/Users/sample/Pictures/a.jpg"]),
        ("Saved ~/Desktop/render.webp", ["~/Desktop/render.webp"]),
        ("Wrote renders/a.png done", ["renders/a.png"]),
        ("See `/tmp/out/shot.png` now", ["/tmp/out/shot.png"]),
        ("Output: /tmp/out/shot.png: ok", ["/tmp/out/shot.png"]),
        ("(see /tmp/out/shot.png)", ["/tmp/out/shot.png"]),
        ("Saved to /tmp/out/shot.PNG.", ["/tmp/out/shot.PNG"]),
        ("⏺ Read(/tmp/out/shot.heic)", ["/tmp/out/shot.heic"]),
        ("\"/tmp/a.gif\",", ["/tmp/a.gif"]),
        ("[/tmp/a.tiff]", ["/tmp/a.tiff"]),
        ("icon.ico", ["icon.ico"]),
    ])
    func onePrintedPath(text: String, expected: [String]) {
        #expect(Self.candidates(text) == [expected], "\(text)")
    }

    @Test func spacesWithoutQuotesJoinBackToARootedWord() {
        #expect(Self.candidates("Saved /tmp/my dir/shot b.png") == [["/tmp/my dir/shot b.png", "b.png"]])
        #expect(Self.candidates("~/My Big Renders/x.png") == [["~/My Big Renders/x.png", "Renders/x.png"]])
        #expect(Self.candidates("/x/shot (1).png") == [["/x/shot (1).png", "(1).png"]])
    }

    @Test func spacesInQuotesAreReadWhole() {
        #expect(Self.candidates("Saved '/tmp/my dir/shot b.png'") == [["/tmp/my dir/shot b.png", "b.png"]])
        #expect(Self.candidates("open \"a b/c.jpg\" ok") == [["a b/c.jpg", "b/c.jpg"]])
        #expect(Self.candidates("`/tmp/q r.png`") == [["/tmp/q r.png", "r.png"]])
    }

    @Test func aJoinIsNotTriedPastFourWordsOrAQuote() {
        #expect(Self.candidates("/a one two three four five.png") == [["five.png"]])
        #expect(Self.candidates("/a one two three four.png") == [["/a one two three four.png", "four.png"]])
        #expect(Self.candidates("'/a' b.png") == [["b.png"]])
    }

    @Test func candidateKinds() throws {
        let joined = try #require(TerminalImagePathDetector.paths(in: LinkInput.textCells("/a b.png")).first)
        #expect(joined.candidates.map(\.kind) == [.joined, .plain])
        let quoted = try #require(TerminalImagePathDetector.paths(in: LinkInput.textCells("'a b.png'")).first)
        #expect(quoted.candidates.map(\.kind) == [.quoted, .plain])
        #expect(!TerminalImagePath.Kind.joined.isPrinted && TerminalImagePath.Kind.plain.isPrinted)
    }

    @Test func severalImagesInOneBlockInPrintOrder() {
        let text = "/tmp/a.png /tmp/b.jpg\nrenders/c.gif and done\n~/d.webp"
        #expect(TerminalImagePathDetector.paths(inText: text).map { $0.paths.last } == [
            "/tmp/a.png", "/tmp/b.jpg", "renders/c.gif", "~/d.webp",
        ])
    }

    @Test(arguments: [
        "https://example.com/a.png", "see http://x/y/shot.jpg.", "a.png:12", "a.png:12:3", "a.png.bak",
        "notes.txt", "Package.swift", ".png", "dir/.png", "a.pngx", "a.png2", "image.svg", "/tmp/a.pdf",
    ])
    func notAnImagePath(text: String) {
        #expect(Self.candidates(text).isEmpty, "\(text)")
    }

    @Test func cellsOfAWrappedPathAndAClickOnEitherRow() throws {
        // A logical line soft-wrapped after column 9: "Saved /tmp/aa" on line 0, "aa/b.png" on line 1.
        let cells = LinkInput.textCells("Saved /tmp/aa") + LinkInput.textCells("aaaa/b.png", line: 1)
        let path = try #require(TerminalImagePathDetector.paths(in: cells).first)
        let ranges = try #require(path.candidates.first?.cellRanges)
        #expect(ranges == [
            TerminalTextPosition(line: 0, column: 6) ..< TerminalTextPosition(line: 0, column: 13),
            TerminalTextPosition(line: 1, column: 0) ..< TerminalTextPosition(line: 1, column: 10),
        ])
        let onFirst = TerminalImagePathDetector.path(at: TerminalTextPosition(line: 0, column: 8), in: cells)
        let onSecond = TerminalImagePathDetector.path(at: TerminalTextPosition(line: 1, column: 3), in: cells)
        #expect(onFirst?.paths == ["/tmp/aaaaaa/b.png"] && onSecond?.paths == ["/tmp/aaaaaa/b.png"])
        #expect(TerminalImagePathDetector.path(at: TerminalTextPosition(line: 0, column: 2), in: cells) == nil)
    }

    private static func position(_ column: Int) -> TerminalTextPosition {
        TerminalTextPosition(line: 0, column: column)
    }

    @Test func aClickOnTheFolderPartKeepsOnlyTheJoinedReading() throws {
        let cells = LinkInput.textCells("Saved /tmp/my dir/b.png")
        let onFolder = try #require(TerminalImagePathDetector.path(at: Self.position(8), in: cells))
        #expect(onFolder.paths == ["/tmp/my dir/b.png"])
        let onName = try #require(TerminalImagePathDetector.path(at: Self.position(20), in: cells))
        #expect(onName.paths == ["/tmp/my dir/b.png", "dir/b.png"])
    }

    @Test func unicodeNamesAndCRLFText() {
        let text = "ảnh/chụp màn hình.png\r\n/tmp/日本.jpg\r\n~/Ảnh/màn hình.png"
        #expect(TerminalImagePathDetector.paths(inText: text).map(\.paths) == [
            ["hình.png"], ["/tmp/日本.jpg"], ["~/Ảnh/màn hình.png", "hình.png"],
        ])
    }

    @Test func aVeryLongLineStaysBounded() {
        let text = String(repeating: "word ", count: 20000) + "/tmp/x.png"
        #expect(TerminalImagePathDetector.paths(inText: text).map(\.paths) == [["/tmp/x.png"]])
        let many = Array(repeating: "'a b.png'", count: 5000).joined(separator: " ")
        #expect(TerminalImagePathDetector.paths(inText: many).count == 5000)
    }

    @Test func theExtensionsMatchTheViewer() {
        #expect(TerminalImagePathDetector.imageExtensions == [
            "png", "jpg", "jpeg", "gif", "heic", "tif", "tiff", "bmp", "webp", "ico",
        ])
    }
}
