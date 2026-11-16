@testable import TerminalCore
import Testing

/// Step 50 X4b (FR-TERM-55): `TerminalPathLocationDetector` finds agent tool lines (`Verb(path)`, `Verb(path:12)`)
/// and bare paths without a line, keeps URLs and the step 49 forms as they were, rejects `1.2.3`, `.env` and paths
/// with spaces, maps unicode (NFC and NFD) to the right cells, and stays linear.
struct PathLocationAgentFormTests {
    private struct Found: Equatable {
        let path: String
        let line: Int
        let column: Int?
        let form: TerminalPathLocationForm
        let printsLine: Bool
    }

    private static func found(_ text: String) -> [Found] {
        TerminalPathLocationDetector.locations(in: LinkInput.textCells(text)).map {
            Found(path: $0.path, line: $0.line, column: $0.column, form: $0.form, printsLine: $0.printsLine)
        }
    }

    private static func agent(_ path: String, _ line: Int? = nil, _ column: Int? = nil) -> Found {
        Found(path: path, line: line ?? 1, column: column, form: .agentTool, printsLine: line != nil)
    }

    private static func bare(_ path: String) -> Found {
        Found(path: path, line: 1, column: nil, form: .bare, printsLine: false)
    }

    @Test(arguments: [
        ("⏺ Update(App/Foo.swift)", "App/Foo.swift", nil, nil),
        ("⏺ Read(src/a.ts)", "src/a.ts", nil, nil),
        ("Write(docs/notes.md).", "docs/notes.md", nil, nil),
        ("Read(README.md)", "README.md", nil, nil),
        ("Edit(./x.ts)", "./x.ts", nil, nil),
        ("Read(/abs/in/project.swift)", "/abs/in/project.swift", nil, nil),
        ("Update(App/Foo.swift:12)", "App/Foo.swift", 12, nil),
        ("Read(src/a.ts:3:7),", "src/a.ts", 3, 7),
        ("Read(app/(group)/page.tsx)", "app/(group)/page.tsx", nil, nil),
        ("Multi_Edit2(lib/b.py)", "lib/b.py", nil, nil),
    ] as [(String, String, Int?, Int?)])
    func agentToolLines(text: String, path: String, line: Int?, column: Int?) {
        #expect(Self.found(text) == [Self.agent(path, line, column)], "\(text)")
    }

    @Test(arguments: [
        ("a/b.swift", "a/b.swift"),
        ("./x.ts", "./x.ts"),
        ("/abs/in/project.swift", "/abs/in/project.swift"),
        ("src/a.c", "src/a.c"),
        ("⎿  Updated App/Foo.swift with 2 additions", "App/Foo.swift"),
        ("• Edited src/main.rs (+3 -1)", "src/main.rs"),
        ("see (lib/x.py).", "lib/x.py"),
        ("\"src/q.go\",", "src/q.go"),
        ("../up/one.json", "../up/one.json"),
        ("types/index.d.ts", "types/index.d.ts"),
        ("media/clip.mp4", "media/clip.mp4"),
        ("Update(App/Foo.swift", "App/Foo.swift"),
    ] as [(String, String)])
    func barePaths(text: String, path: String) {
        #expect(Self.found(text) == [Self.bare(path)], "\(text)")
    }

    @Test(arguments: [
        "1.2.3", "v1.2/3.4", ".env", "config/.env", "a.c", "README.md", "and/or", "I/O.", "dir/", "a/b.ts(3,5)",
        "src/a.ts(3,5)", "x/y.c:0", "C:\\x\\y.c", "C:/x/y.c", "Bash(npm", "Bash(ls)", "Read()", "Read(:3)",
        "(Read(a/b.c))x", "2026/11/16", "a/b.", "a/b._x",
    ])
    func detectsNothing(text: String) {
        #expect(Self.found(text).isEmpty, "\(text)")
    }

    @Test(arguments: [
        "http://x.example/src/a.swift", "https://h.example/a/b.ts", "file:///p/a/b.swift", "x=https://h.example/a.c",
        "Fetch(https://h.example/a/b.ts)",
    ])
    func urlsStayURLs(text: String) {
        #expect(Self.found(text).isEmpty, "\(text)")
    }

    /// A path with a space is never read as one path: each word is a run of its own.
    @Test func pathWithASpaceIsNotOnePath() {
        let paths = Self.found("Update(My Project/a.swift) and my dir/b.swift").map(\.path)
        #expect(!paths.contains("My Project/a.swift"))
        #expect(!paths.contains("my dir/b.swift"))
        #expect(paths == ["Project/a.swift", "dir/b.swift"], "the words after the space are checked on their own")
    }

    @Test func stepFortyNineFormsAreUnchanged() {
        #expect(Self.found("src/a.swift:3:2") == [
            Found(path: "src/a.swift", line: 3, column: 2, form: .lineSuffix, printsLine: true),
        ])
    }

    /// Only the path (and its numbers) inside the parentheses is underlined; the tooltip text is the path.
    @Test func agentCellRangesCoverThePathOnly() throws {
        let location = try #require(TerminalPathLocationDetector.locations(in: LinkInput.textCells(
            "⏺ Update(App/Foo.swift)"
        )).first)
        #expect(location.cellRanges == [LinkInput.cells(0, 9, 22)])
        #expect(location.text == "App/Foo.swift")
        let numbered = try #require(TerminalPathLocationDetector.locations(in: LinkInput.textCells(
            "Read(a/b.c:12)"
        )).first)
        #expect(numbered.cellRanges == [LinkInput.cells(0, 5, 13)])
        #expect(numbered.text == "a/b.c:12")
    }

    @Test func bareCellRangesCoverThePath() throws {
        let location = try #require(TerminalPathLocationDetector.locations(in: LinkInput.textCells(
            "see (lib/x.py)."
        )).first)
        #expect(location.cellRanges == [LinkInput.cells(0, 5, 13)])
        #expect(location.text == "lib/x.py")
    }

    /// Vietnamese names: precomposed (NFC) and decomposed (NFD, as macOS file names come back) both match; a
    /// decomposed letter is one cell with its marks (`LinkInput.textCells` puts each scalar in its own cell, so this
    /// uses cells built per character).
    @Test func unicodeNamesInNFCAndNFD() throws {
        #expect(Self.found("Update(tài liệu/ghi chú.md)").isEmpty, "a name with spaces")
        let name = "src/tiếng/việt.swift"
        #expect(Self.found("Read(\(name))") == [Self.agent(name)])
        let decomposed = name.decomposedStringWithCanonicalMapping
        let cells = Self.characterCells("Read(\(decomposed))")
        let location = try #require(TerminalPathLocationDetector.locations(in: cells).first)
        #expect(location.path == decomposed)
        #expect(location.path.precomposedStringWithCanonicalMapping == name)
        #expect(location.cellRanges == [LinkInput.cells(0, 5, 5 + name.count)])
        #expect(Self.foundCells(Self.characterCells(decomposed)) == [Self.bare(decomposed)])
    }

    /// SEC-01 style: hostile runs for the new forms are read in linear steps (counted, no timing).
    private static let hostileRuns: [String] = {
        let verbAndSlashes = String(repeating: "a", count: 5120) + "("
        let slashes = String(repeating: "b/", count: 2000) + ")"
        let manySlashes = String(repeating: "/", count: 5120) + "a.swift"
        let manyOpeners = String(repeating: "(", count: 5120) + "a/b.swift"
        return [
            verbAndSlashes + slashes, String(repeating: "Read(", count: 1024), String(repeating: "a/b.c)", count: 853),
            manySlashes, manyOpeners, String(repeating: "Verb(a/b.c:1) ", count: 365),
        ]
    }()

    @Test(arguments: hostileRuns)
    func workIsLinear(text: String) {
        let cells = LinkInput.textCells(text)
        var steps = 0
        _ = TerminalPathLocationDetector.locations(in: cells, steps: &steps)
        #expect(steps <= 8 * cells.count, "\(steps) steps for \(cells.count) cells")
    }

    /// One cell per `Character` (a base letter with its combining marks shares a cell, as on the terminal grid).
    private static func characterCells(_ text: String) -> [TerminalTextCell] {
        text.enumerated().map { offset, character in
            TerminalTextCell(line: 0, column: offset, end: offset + 1, scalars: Array(character.unicodeScalars))
        }
    }

    private static func foundCells(_ cells: [TerminalTextCell]) -> [Found] {
        TerminalPathLocationDetector.locations(in: cells).map {
            Found(path: $0.path, line: $0.line, column: $0.column, form: $0.form, printsLine: $0.printsLine)
        }
    }
}
