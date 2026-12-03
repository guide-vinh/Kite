import AppKit
import TerminalCore
@testable import TerminalKit
import Testing

/// Step 50 X6: Vietnamese in NFC and in NFD (as macOS writes file names) on both engines, in the system font and in
/// Menlo, light and dark. Each sample is printed in both forms on rows three apart (blank rows between, so a mark
/// that leaves its cell stays in the sample's own band): the cells hold the letters, the NFD form takes the cells of
/// the NFC form, its ink stays inside the word's columns, and on the Kite engine it draws the very pixels of the NFC
/// form (a cluster that composes to one scalar draws as that scalar, `TerminalGlyphCache.composedScalar`). Selection
/// and copy return the text as sent; find matches NFC and NFD queries. Renders go to `KITE_SNAPSHOT_DIR` when set
/// (`agent-nfd-<engine>-<font>-<variant>@2x.png`).
@MainActor
@Suite(.mainActorHeavy)
struct AgentVietnameseNFDTests {
    nonisolated static let words = [
        "Ti\u{1EBF}ng Vi\u{1EC7}t", "Nguy\u{1EC5}n", "\u{1EDF} \u{0111}\u{00E2}u", "qu\u{1ED1}c ng\u{1EEF}",
        AgentTextFixture.fileName,
    ]
    /// Rows from one sample's NFC row to its NFD row, and from one sample to the next form.
    static let rowStride = 3
    static let columns = 40
    static let rows = 2 + 2 * rowStride * 5
    /// Device pixels the NFD ink may pass the NFC ink's right edge (anti-aliasing).
    static let inkSlack: CGFloat = 1

    struct Case: Sendable, CustomTestStringConvertible {
        let kind: AgentEngineKind
        let font: AgentGlyphTests.FontChoice
        let variant: KiteSkyTheme.Variant

        var testDescription: String {
            "agent-nfd-\(kind.rawValue)-\(font.rawValue)-\(variant.rawValue)@2x"
        }
    }

    private nonisolated static let cases = AgentEngineKind.allCases.flatMap { kind in
        AgentGlyphTests.FontChoice.allCases.flatMap { font in
            KiteSkyTheme.Variant.allCases.map { Case(kind: kind, font: font, variant: $0) }
        }
    }

    /// The text row of `word`'s `nfd` form (0-based); row 0 stays blank.
    static func row(of index: Int, nfd: Bool) -> Int {
        1 + (2 * index + (nfd ? 1 : 0)) * rowStride
    }

    static var screen: String {
        let lines = words.flatMap { [$0, $0.decomposedStringWithCanonicalMapping] }
        let body = lines.map { $0 + String(repeating: "\r\n", count: rowStride) }.joined()
        return AgentSequences.hideCursor + "\r\n" + body
    }

    private static func make(
        _ kind: AgentEngineKind,
        font: AgentGlyphTests.FontChoice = .system,
        variant: KiteSkyTheme.Variant = .light
    ) throws -> any AgentTestEngine {
        try AgentEngines.make(kind, columns: columns, rows: rows, variant: variant, fontName: font.fontName)
    }

    @Test(arguments: AgentEngineKind.allCases)
    func cellsHoldTheLettersAndTheNFCWidth(kind: AgentEngineKind) throws {
        let engine = try Self.make(kind)
        engine.output(Self.screen)
        for (index, word) in Self.words.enumerated() {
            let letters = word.map(String.init)
            for nfd in [false, true] {
                let cells = engine.cells(row: Self.row(of: index, nfd: nfd))
                let read = cells.prefix(letters.count).map(\.precomposedStringWithCanonicalMapping)
                #expect(Array(read) == letters, "\(kind) \(word) nfd \(nfd)")
                #expect(cells.dropFirst(letters.count).allSatisfy { $0.trimmingCharacters(in: .whitespaces).isEmpty })
            }
        }
        for word in Self.words {
            let nfc = try Self.make(kind), nfd = try Self.make(kind)
            nfc.output(word)
            nfd.output(word.decomposedStringWithCanonicalMapping)
            #expect(nfd.cursor.column == nfc.cursor.column, "\(kind) \(word)")
            #expect(nfc.cursor.column == word.count)
        }
    }

    @Test(.tags(.rendering), .runsRendering, arguments: cases)
    func decomposedInkStaysInsideTheWord(_ render: Case) throws {
        let engine = try Self.make(render.kind, font: render.font, variant: render.variant)
        engine.output(Self.screen)
        let rep = try engine.snapshot()
        try AgentRenderTests.write(rep, name: render.testDescription)
        let ink = AgentInk(rep)
        let scale = CGFloat(rep.pixelsWide) / engine.view.bounds.width
        let cell = engine.cellSize
        for (index, word) in Self.words.enumerated() {
            let band = { (nfd: Bool) in
                CGRect(
                    x: 0, y: CGFloat(Self.row(of: index, nfd: nfd) - 1) * cell.height * scale,
                    width: CGFloat(rep.pixelsWide), height: CGFloat(Self.rowStride) * cell.height * scale
                )
            }
            let nfcBox = try #require(ink.inkBox(in: band(false)), "\(word) NFC drew")
            let nfdBox = try #require(ink.inkBox(in: band(true)), "\(word) NFD drew")
            let wordEnd = CGFloat(word.count) * cell.width * scale
            #expect(nfdBox.maxX <= max(nfcBox.maxX, wordEnd) + Self.inkSlack, "\(render) \(word): \(nfdBox)")
            #expect(nfdBox.minX >= nfcBox.minX - Self.inkSlack, "\(render) \(word): \(nfdBox)")
            if render.kind == .kite {
                let nfc = Self.pixels(ink, band(false)), nfd = Self.pixels(ink, band(true))
                #expect(nfc == nfd, "\(render) \(word): NFD draws the NFC pixels")
            }
        }
    }

    /// The ink mask of `rect`, row by row.
    private static func pixels(_ ink: AgentInk, _ rect: CGRect) -> [Bool] {
        (Int(rect.minY) ..< min(ink.pixelsHigh, Int(rect.maxY))).flatMap { y in
            (Int(rect.minX) ..< min(ink.pixelsWide, Int(rect.maxX))).map { ink.isInk(x: $0, y: y) }
        }
    }

    @Test(arguments: AgentEngineKind.allCases)
    func selectAllCopiesTheTextAsSent(kind: AgentEngineKind) throws {
        let text = Self.words.map(\.decomposedStringWithCanonicalMapping).joined(separator: " ")
        let engine = try Self.make(kind)
        engine.output(text)
        let copied = try #require(Self.selectAllText(engine)).trimmingCharacters(in: .whitespacesAndNewlines)
        #expect(Array(copied.unicodeScalars) == Array(text.unicodeScalars), "\(kind)")
    }

    private static func selectAllText(_ engine: any AgentTestEngine) -> String? {
        if let kite = engine as? KiteAgentEngine {
            kite.gridView.selectAll(nil)
            return kite.gridView.selection.map { kite.gridView.copiedText(of: $0) }
        }
        if let swiftTerm = engine as? SwiftTermAgentEngine {
            swiftTerm.terminalView.selectAll()
            return swiftTerm.terminalView.getSelection()
        }
        return nil
    }

    @Test(arguments: AgentEngineKind.allCases, [false, true])
    func findMatchesNFCAndNFDQueries(kind: AgentEngineKind, nfdQuery: Bool) throws {
        for word in Self.words {
            let engine = try Self.make(kind)
            engine.output("> " + word.decomposedStringWithCanonicalMapping + " <")
            let query = nfdQuery ? word.decomposedStringWithCanonicalMapping : word
            #expect(Self.finds(query, in: engine), "\(kind) \(word) nfd query \(nfdQuery)")
        }
    }

    private static func finds(_ query: String, in engine: any AgentTestEngine) -> Bool {
        if let kite = engine as? KiteAgentEngine {
            let reader = kite.engine.withState { TerminalBufferReader(screen: $0.emulator.screen) }
            let result = TerminalSearch.search(query: query, in: reader)
            return result.matches.count == 1 && result.matches.first?.start.column == 2
        }
        if let swiftTerm = engine as? SwiftTermAgentEngine {
            guard swiftTerm.terminalView.findNext(query, scrollToResult: false) else {
                return false
            }
            let selected = swiftTerm.terminalView.getSelection() ?? ""
            return selected.trimmingCharacters(in: .whitespaces) == query
        }
        return false
    }
}
