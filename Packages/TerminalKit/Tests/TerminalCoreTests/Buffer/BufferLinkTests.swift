@testable import TerminalCore
import Testing

/// OSC 8 links per column in `TerminalBufferLine` (brief T12 A1): screen rows through the link table, scrollback
/// lines through their link runs, a link across a soft wrap, wide characters.
struct BufferLinkTests {
    private typealias Input = ScreenInput
    private typealias Probe = BufferProbe
    private static let linkA = TerminalHyperlink(uri: "https://a.example/", id: nil)
    private static let linkB = TerminalHyperlink(uri: "https://b.example/", id: "b")

    private static let bytes = Input.text("x") + LinkInput.open(linkA.uri) + Input.text("ab") + LinkInput.close +
        Input.text("y") + LinkInput.open(linkB.uri, id: "b") + Input.text("中") + LinkInput.close

    @Test func screenRowReadsLinksThroughTheTable() throws {
        let emulator = Probe.emulator(columns: 8, rows: 2, Self.bytes)
        let line = try #require(Probe.reader(emulator).line(0))
        #expect(line.hyperlink(at: 0) == nil)
        #expect(line.hyperlink(at: 1) == Self.linkA)
        #expect(line.hyperlink(at: 2) == Self.linkA)
        #expect(line.hyperlink(at: 3) == nil)
        #expect(line.hyperlink(at: 4) == Self.linkB)
        #expect(line.hyperlink(at: 5) == Self.linkB)
        #expect(line.hyperlink(at: 6) == nil)
        #expect(line.hyperlink(at: -1) == nil)
        #expect(line.hyperlink(at: 8) == nil)
    }

    @Test func scrollbackLineReadsLinksFromItsRuns() throws {
        let emulator = Probe.emulator(columns: 8, rows: 1, Self.bytes + Input.crlf + Input.text("z"))
        let reader = Probe.reader(emulator)
        #expect(reader.screenFirstLine == 1)
        let line = try #require(reader.line(0))
        #expect((0 ..< 8).map { line.hyperlink(at: $0) } == [
            nil, Self.linkA, Self.linkA, nil, Self.linkB, Self.linkB, nil, nil,
        ])
        #expect(line.hyperlink(at: 20) == nil)
    }

    @Test func linkCrossingASoftWrapIsOnBothRowsOnScreenAndInScrollback() throws {
        let bytes = Input.text("ab") + LinkInput.open(Self.linkA.uri) + Input.text("cdef") + LinkInput.close
        var emulator = Probe.emulator(columns: 4, rows: 2, bytes)
        var reader = Probe.reader(emulator)
        var first = try #require(reader.line(0))
        var second = try #require(reader.line(1))
        #expect(first.isSoftWrapped)
        #expect((0 ..< 4).map { first.hyperlink(at: $0) } == [nil, nil, Self.linkA, Self.linkA])
        #expect((0 ..< 4).map { second.hyperlink(at: $0) } == [Self.linkA, Self.linkA, nil, nil])
        emulator.feed(Input.crlf + Input.crlf)
        reader = Probe.reader(emulator)
        #expect(reader.screenFirstLine == 2)
        first = try #require(reader.line(0))
        second = try #require(reader.line(1))
        #expect((0 ..< 4).map { first.hyperlink(at: $0) } == [nil, nil, Self.linkA, Self.linkA])
        #expect((0 ..< 4).map { second.hyperlink(at: $0) } == [Self.linkA, Self.linkA, nil, nil])
    }
}
