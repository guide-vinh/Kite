@testable import TerminalCore
import Testing

/// `TerminalPathLocationDetector` (brief 49 P3, FR-TERM-26): the forms, trailing punctuation, URLs, rejected
/// numbers and paths, wide characters, wraps and the linear work bound. `src/a.c` (a bare path) moved to
/// `PathLocationAgentFormTests` in step 50 X4b, which made bare paths a form (FR-TERM-55).
struct PathLocationDetectorTests {
    private typealias Input = ScreenInput
    private typealias Probe = BufferProbe

    private struct Found: Equatable {
        let path: String
        let line: Int
        let column: Int?
    }

    private static func found(_ text: String) -> [Found] {
        TerminalPathLocationDetector.locations(in: LinkInput.textCells(text)).map {
            Found(path: $0.path, line: $0.line, column: $0.column)
        }
    }

    @Test(arguments: [
        ("Sources/App/Foo.swift:12:5", "Sources/App/Foo.swift", 12, 5),
        ("./a.ts:3", "./a.ts", 3, nil),
        ("../x:7", "../x", 7, nil),
        ("/abs/path/x.c:10:2:", "/abs/path/x.c", 10, 2),
        ("main.rs:4", "main.rs", 4, nil),
        ("a/b.c:12: error: no", "a/b.c", 12, nil),
        ("see src/a.c:3.", "src/a.c", 3, nil),
        ("at f (src/a.js:3:5)", "src/a.js", 3, 5),
        ("[lib/b.py:9],", "lib/b.py", 9, nil),
        ("app/(group)/page.tsx:3", "app/(group)/page.tsx", 3, nil),
        ("app/[slug]/page.tsx:3:1", "app/[slug]/page.tsx", 3, 1),
        ("\"src/q.go:8\"", "src/q.go", 8, nil),
        ("--> src/main.rs:3:5", "src/main.rs", 3, 5),
        ("dir/Makefile:2", "dir/Makefile", 2, nil),
        ("src/ü/é.swift:1", "src/ü/é.swift", 1, nil),
    ] as [(String, String, Int, Int?)])
    func detectsTheLocation(text: String, path: String, line: Int, column: Int?) {
        #expect(Self.found(text) == [Found(path: path, line: line, column: column)], "\(text)")
    }

    @Test(arguments: [
        "Makefile:3", ".env:2", "1.2:3", "127.0.0.1:8080", "localhost:3000", "a.c", "a.c:", "a.c:x",
        "a.c:0", "a.c:3:0", "a.c:0:4", "C:\\x\\y.c:3", "C:/x/y.c:3", "a/b.c:-3", "a/b.c:+3", "a/b.c:٣",
        "a/b.c:99999999999999999999", "a/b.c:3:99999999999999999999", "src/a.ts(3,5)", "", ":3", "/:x",
        "http://x/a.c:3", "https://h.example/src/a.c:3:5", "file:///p/a.c:3", "ssh://h/a.c:3", "x=http://h/a.c:3",
    ])
    func detectsNothing(text: String) {
        #expect(Self.found(text).isEmpty, "\(text)")
    }

    @Test func findsSeveralInOrderAndSkipsTheURL() {
        let text = "a/b.c:1 http://x/y.c:2 ./z.ts:3:4"
        #expect(Self.found(text) == [
            Found(path: "a/b.c", line: 1, column: nil), Found(path: "./z.ts", line: 3, column: 4),
        ])
    }

    @Test func cellRangesCoverThePathAndTheNumbersOnly() throws {
        let location = try #require(TerminalPathLocationDetector.locations(in: LinkInput.textCells("x (a/b.c:12:3):"))
            .first)
        #expect(location.cellRanges == [LinkInput.cells(0, 3, 13)])
        #expect(location.text == "a/b.c:12:3")
    }

    @Test func wideCharactersBeforeTheMatchMapToTheirCells() throws {
        // "中文 " takes columns 0–4; the path starts at column 5.
        let reader = Probe.reader(Probe.emulator(columns: 30, rows: 2, Input.text("中文 a/b.c:7")))
        let location = try #require(TerminalPathLocationDetector.locations(around: 0, in: reader).first)
        #expect(location.cellRanges == [LinkInput.cells(0, 5, 12)])
        #expect(location.path == "a/b.c")
    }

    @Test func wrappedLogicalLineIsReadAcrossRows() throws {
        // 8 columns: "ab src/main.c:42" wraps after "ab src/m".
        let reader = Probe.reader(Probe.emulator(columns: 8, rows: 3, Input.text("ab src/main.c:42")))
        let location = try #require(TerminalPathLocationDetector.locations(around: 1, in: reader).first)
        #expect(location.path == "src/main.c")
        #expect(location.line == 42)
        #expect(location.cellRanges == [LinkInput.cells(0, 3, 8), LinkInput.cells(1, 0, 8)])
    }

    @Test func pathLongerThanTheLimitIsNotReported() {
        let fits = "a/" + String(repeating: "b", count: TerminalLimits.maxPathLocationBytes - 2)
        #expect(Self.found(fits + ":1").map(\.path) == [fits])
        #expect(Self.found(fits + "b:1").isEmpty)
    }

    @Test func locationAtAPositionFindsOnlyItsCells() {
        let cells = LinkInput.textCells("go a/b.c:2 now")
        let hit = TerminalPathLocationDetector.location(at: TerminalTextPosition(line: 0, column: 9), in: cells)
        #expect(hit?.path == "a/b.c")
        #expect(TerminalPathLocationDetector.location(at: TerminalTextPosition(line: 0, column: 10), in: cells) == nil)
        #expect(TerminalPathLocationDetector.location(at: TerminalTextPosition(line: 0, column: 1), in: cells) == nil)
    }

    /// SEC-01 style: a whole detection window of hostile text is read in linear steps (counted, no timing).
    @Test(arguments: [
        String(repeating: "(", count: 5120) + "a/b.c:1",
        String(repeating: ":1", count: 2560),
        String(repeating: "a", count: 5119) + ":" + String(repeating: "9", count: 5000),
        String(repeating: "a/b.c:1)", count: 640),
        String(repeating: "http://a ", count: 568),
        String(repeating: ".", count: 5120),
    ])
    func workIsLinear(text: String) {
        let cells = LinkInput.textCells(text)
        var steps = 0
        _ = TerminalPathLocationDetector.locations(in: cells, steps: &steps)
        #expect(steps <= 8 * cells.count, "\(steps) steps for \(cells.count) cells")
    }
}
