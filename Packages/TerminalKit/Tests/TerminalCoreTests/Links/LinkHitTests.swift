@testable import TerminalCore
import Testing

/// `TerminalLinkHit` (brief T12 A3): OSC 8 runs, detected URLs, OSC 8 over detection, wraps, wide characters,
/// scrollback.
struct LinkHitTests {
    private typealias Input = ScreenInput
    private typealias Probe = BufferProbe

    private static func hit(
        _ bytes: [UInt8],
        columns: Int = 20,
        rows: Int = 3,
        line: Int = 0,
        column: Int
    ) -> TerminalLinkTarget? {
        let reader = Probe.reader(Probe.emulator(columns: columns, rows: rows, bytes))
        return TerminalLinkHit.link(at: TerminalTextPosition(line: line, column: column), in: reader)
    }

    @Test func osc8WithoutIDCoversItsRun() {
        let bytes = Input.text("go ") + LinkInput.open("https://a.example/") + Input.text("here") + LinkInput.close +
            Input.text(" now")
        let expected = TerminalLinkTarget(
            uri: "https://a.example/",
            source: .osc8,
            cellRanges: [LinkInput.cells(0, 3, 7)]
        )
        #expect(Self.hit(bytes, column: 3) == expected)
        #expect(Self.hit(bytes, column: 6) == expected)
        #expect(Self.hit(bytes, column: 2) == nil)
        #expect(Self.hit(bytes, column: 7) == nil)
    }

    @Test func osc8WithIDDoesNotJoinOtherRunsWithTheSameID() {
        let link = LinkInput.open("https://a.example/", id: "x")
        let bytes = link + Input.text("ab") + LinkInput.close + Input.text("--") + link + Input.text("cd")
        let first = Self.hit(bytes, column: 1)
        #expect(first?.cellRanges == [LinkInput.cells(0, 0, 2)])
        #expect(first?.source == .osc8)
        #expect(Self.hit(bytes, column: 4)?.cellRanges == [LinkInput.cells(0, 4, 6)])
    }

    @Test func osc8WinsOverADetectedURLOnTheSameCell() {
        let bytes = LinkInput.open("https://osc.example/") + Input.text("https://printed.example") + LinkInput.close
        let target = Self.hit(bytes, columns: 30, column: 5)
        #expect(target?.uri == "https://osc.example/")
        #expect(target?.source == .osc8)
    }

    @Test func osc8RunCrossesASoftWrap() {
        let bytes = Input.text("ab") + LinkInput.open("https://a.example/") + Input.text("cdefgh") + LinkInput.close
        let expected = [LinkInput.cells(0, 2, 4), LinkInput.cells(1, 0, 4)]
        #expect(Self.hit(bytes, columns: 4, column: 3)?.cellRanges == expected)
        #expect(Self.hit(bytes, columns: 4, line: 1, column: 0)?.cellRanges == expected)
    }

    @Test func detectedURLInsideParenthesesWithTrailingPunctuation() {
        let bytes = Input.text("(see https://x.y/a_(b)).")
        let target = Self.hit(bytes, columns: 30, column: 10)
        #expect(target == TerminalLinkTarget(
            uri: "https://x.y/a_(b)",
            source: .detected,
            cellRanges: [LinkInput.cells(0, 5, 22)]
        ))
        #expect(Self.hit(bytes, columns: 30, column: 22) == nil)
        #expect(Self.hit(bytes, columns: 30, column: 23) == nil)
        #expect(Self.hit(bytes, columns: 30, column: 4) == nil)
    }

    @Test func detectedURLWrappedOverTwoRowsIsOneTarget() {
        let bytes = Input.text("go https://x.y/abc ok")
        let expected = TerminalLinkTarget(
            uri: "https://x.y/abc",
            source: .detected,
            cellRanges: [LinkInput.cells(0, 3, 10), LinkInput.cells(1, 0, 8)]
        )
        #expect(Self.hit(bytes, columns: 10, column: 4) == expected)
        #expect(Self.hit(bytes, columns: 10, line: 1, column: 7) == expected)
        #expect(Self.hit(bytes, columns: 10, line: 1, column: 8) == nil)
    }

    @Test func clickOnAWideCharacterInsideAURL() {
        let bytes = Input.text("https://中.y/")
        let expected = TerminalLinkTarget(
            uri: "https://中.y/",
            source: .detected,
            cellRanges: [LinkInput.cells(0, 0, 13)]
        )
        #expect(Self.hit(bytes, column: 8) == expected)
        #expect(Self.hit(bytes, column: 9) == expected)
    }

    @Test func javascriptTextIsNotDetected() {
        #expect(Self.hit(Input.text("javascript:alert(1)"), column: 3) == nil)
    }

    @Test func hitsInScrollbackLines() {
        let bytes = LinkInput.open("https://osc.example/") + Input.text("old") + LinkInput.close +
            Input.text(" https://x.y") + Input.crlf + Input.text("new")
        let reader = Probe.reader(Probe.emulator(columns: 20, rows: 1, bytes))
        #expect(reader.screenFirstLine == 1)
        let osc = TerminalLinkHit.link(at: TerminalTextPosition(line: 0, column: 1), in: reader)
        #expect(osc == TerminalLinkTarget(
            uri: "https://osc.example/",
            source: .osc8,
            cellRanges: [LinkInput.cells(0, 0, 3)]
        ))
        let detected = TerminalLinkHit.link(at: TerminalTextPosition(line: 0, column: 6), in: reader)
        #expect(detected == TerminalLinkTarget(
            uri: "https://x.y",
            source: .detected,
            cellRanges: [LinkInput.cells(0, 4, 15)]
        ))
    }

    @Test func positionsOutsideTheBufferHitNothing() {
        let bytes = Input.text("https://x.y")
        #expect(Self.hit(bytes, column: -1) == nil)
        #expect(Self.hit(bytes, column: 20) == nil)
        #expect(Self.hit(bytes, line: 9, column: 0) == nil)
        #expect(Self.hit(bytes, column: 15) == nil)
    }

    /// Brief 49 P3: a `path:line[:col]` is a link target of its own source, after OSC 8 and URLs.
    @Test func pathLocationIsATarget() throws {
        let target = try #require(Self.hit(Input.text("at src/a.c:3:4 x"), columns: 30, column: 6))
        let location = TerminalPathLocation(
            path: "src/a.c", line: 3, column: 4, cellRanges: [LinkInput.cells(0, 3, 14)]
        )
        #expect(target == TerminalLinkTarget(pathLocation: location))
        #expect(target.source == .pathLocation)
        #expect(target.uri == "src/a.c:3:4")
        #expect(Self.hit(Input.text("at src/a.c:3:4 x"), columns: 30, column: 14) == nil)
    }

    @Test func osc8AndURLsWinOverAPath() {
        let osc = LinkInput.open("https://osc.example/") + Input.text("src/a.c:3") + LinkInput.close
        #expect(Self.hit(osc, columns: 30, column: 2)?.source == .osc8)
        let url = Self.hit(Input.text("http://x.example/a.c:3"), columns: 30, column: 18)
        #expect(url?.source == .detected)
        #expect(url?.uri == "http://x.example/a.c:3")
    }
}
