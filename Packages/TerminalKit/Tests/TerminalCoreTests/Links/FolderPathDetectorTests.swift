@testable import TerminalCore
import Testing

/// FOLDERLINK (FR-TERM-107): the text under a cell read as a folder path: absolute and `~/` only, in quotes, backticks
/// and parentheses, before punctuation, with spaces, across a soft wrap. Plain text and URLs give nothing.
struct FolderPathDetectorTests {
    /// The readings of the cell one character into `marker`, longest first.
    private static func readings(_ text: String, at marker: String) throws -> [String] {
        let start = try #require(text.range(of: marker)).lowerBound
        let column = text.unicodeScalars.distance(from: text.startIndex, to: start) + 1
        let position = TerminalTextPosition(line: 0, column: column)
        return TerminalImagePathDetector.folderPath(at: position, in: LinkInput.textCells(text))?.paths ?? []
    }

    @Test(arguments: [
        ("/srv/kite/file-mau", "kite", "/srv/kite/file-mau"),
        ("~/samples/out", "out", "~/samples/out"),
        ("See `/srv/out`", "srv", "/srv/out"),
        ("in \"/srv/out\",", "srv", "/srv/out"),
        ("(/srv/out)", "srv", "/srv/out"),
        ("(see /srv/out)", "srv", "/srv/out"),
        ("[/srv/out].", "srv", "/srv/out"),
        ("to /srv/out.", "srv", "/srv/out"),
        ("to /srv/out,", "srv", "/srv/out"),
        ("/srv/out:", "srv", "/srv/out"),
        ("/srv/out...", "srv", "/srv/out"),
        ("List(/srv/out)", "srv", "/srv/out"),
        ("/srv/out/", "srv", "/srv/out/"),
        ("/srv/Tools.app", "Tools", "/srv/Tools.app"),
        ("/srv/.config", "config", "/srv/.config"),
        ("/srv/bản-vẽ", "vẽ", "/srv/bản-vẽ"),
    ])
    func onePrintedFolder(text: String, marker: String, expected: String) throws {
        #expect(try Self.readings(text, at: marker) == [expected], "\(text)")
    }

    @Test(arguments: [
        ("and/or", "or"), ("src/app", "app"), ("./src", "src"), ("a / b", "a "), ("// note", "/ n"),
        ("//host/x", "host"),
        ("https://example.com/srv/out", "srv"), ("file:///srv/out", "srv"), ("~", "~"), ("~/", "~"), ("~sam/x", "sam"),
        ("out=/srv/out", "srv"), ("plain words", "words"),
    ])
    func notAFolderPath(text: String, marker: String) throws {
        #expect(try Self.readings(text, at: marker).isEmpty, "\(text)")
    }

    @Test func spacesInQuotesAreReadWholeFromAnyCell() throws {
        for marker in ["/srv", "my", "y dir", " dir"] {
            let found = try Self.readings("Saved '/srv/my dir' now", at: marker)
            #expect(found.first == "/srv/my dir", "\(marker)")
        }
        #expect(try Self.readings("run `ls /srv/out -la`", at: "srv") == ["/srv/out -la", "/srv/out"])
    }

    @Test func spacesWithoutQuotesTryTheLongestReadingFirst() throws {
        let text = "/srv/my dir is here"
        #expect(try Self.readings(text, at: "srv")
            == ["/srv/my dir is here", "/srv/my dir is", "/srv/my dir", "/srv/my"])
        #expect(try Self.readings(text, at: "dir") == ["/srv/my dir is here", "/srv/my dir is", "/srv/my dir"])
        #expect(try Self.readings("/srv/copy (1)", at: "srv") == ["/srv/copy (1)", "/srv/copy"])
        #expect(try Self.readings("/a one two three four five", at: "five").isEmpty, "at most four words are joined")
        #expect(try Self.readings("/srv/my  dir", at: "dir").isEmpty, "over single spaces only")
    }

    @Test func theReadingCoversItsCellsAcrossARowBreak() throws {
        let cells = LinkInput.textCells("to /srv/lo", line: 0) + LinkInput.textCells("ng/out.", line: 1)
        let found = try #require(
            TerminalImagePathDetector.folderPath(at: TerminalTextPosition(line: 1, column: 4), in: cells)
        )
        #expect(found.paths == ["/srv/long/out"])
        #expect(found.candidates.first?.cellRanges == [
            TerminalTextPosition(line: 0, column: 3) ..< TerminalTextPosition(line: 0, column: 10),
            TerminalTextPosition(line: 1, column: 0) ..< TerminalTextPosition(line: 1, column: 6),
        ])
        let punctuation = TerminalTextPosition(line: 1, column: 6)
        #expect(TerminalImagePathDetector.folderPath(at: punctuation, in: cells) == nil, "the full stop is not on it")
    }
}
