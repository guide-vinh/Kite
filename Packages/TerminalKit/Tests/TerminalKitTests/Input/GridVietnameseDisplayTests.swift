import AppKit
import Foundation
import TerminalCore
@testable import TerminalKit
import Testing

/// Engine: Kite terminal. `ệ` as sent by programs, precomposed (NFC) and decomposed in both mark orders (NFD): one
/// cell, selected and copied as sent, found by find (`TerminalSearch` compares both sides in NFC and keeps
/// diacritics). Decomposed file names as `ls` prints them.
@MainActor
struct GridVietnameseDisplayTests {
    nonisolated static let forms = ["\u{1EC7}", "e\u{0323}\u{0302}", "e\u{0302}\u{0323}"]
    private static let decomposedFileName = "Tie\u{0302}\u{0301}ng Vie\u{0323}\u{0302}t.txt"

    private static func harness(_ text: String) throws -> GridMouseHarness {
        let harness = try GridMouseHarness()
        harness.feed(text)
        return harness
    }

    @Test(arguments: forms)
    func aLetterTakesOneCellWhateverItsForm(form: String) throws {
        let harness = try Self.harness(form + "x")
        let row = try #require(harness.view.rows.first).row
        #expect(row.cells[0].width == .narrow)
        #expect(row.characters(at: 0) == Array(form.unicodeScalars))
        #expect(row.cells[1].scalar == "x")
        #expect(harness.view.cursor.column == 2)
    }

    @Test(arguments: forms)
    func draggingOverTheCellCopiesTheLetterAsSent(form: String) throws {
        let harness = try Self.harness(form + "x")
        try harness.drag(from: (0, 0.5), through: [(1, 0.5)])
        let copied = try #require(harness.copiedText())
        #expect(Array(copied.unicodeScalars) == Array(form.unicodeScalars))
    }

    @Test(arguments: forms, forms)
    func findMatchesTheLetterInAnyForm(fed: String, query: String) async throws {
        let driver = try FindTestDriver(harness: Self.harness("ab" + fed + "c"))
        driver.perform(.showFindInterface)
        try await driver.search(query)
        #expect(try driver.matchCount() == 1, "query \(Array(query.unicodeScalars))")
        let match = try #require(driver.controller().result.matches.first)
        #expect(match.start.column == 2)
    }

    @Test func aDecomposedFileNameFromLsKeepsItsLettersAndCellCount() throws {
        let harness = try Self.harness(Self.decomposedFileName)
        #expect(harness.view.cursor.column == Self.decomposedFileName.count)
        let row = try #require(harness.view.rows.first)
        #expect(GridMouseHarness.text(of: row) == Self.decomposedFileName)
    }

    /// The same pixels whatever the form, so a decomposed letter draws like the precomposed one.
    @Test(arguments: forms.dropFirst())
    func decomposedDrawsLikePrecomposed(form: String) throws {
        let reference = try Self.pixels(of: "\u{1EC7}")
        #expect(try Self.pixels(of: form) == reference)
        #expect(try Self.pixels(of: "e") != reference, "the render shows the letter")
    }

    private static func pixels(of text: String) throws -> [TerminalRGB] {
        let harness = try GridInputHarness()
        harness.feed("a" + text + "b")
        let renderer = harness.view.renderer
        let size = CGSize(width: renderer.metrics.cellWidth * 4, height: renderer.metrics.cellHeight)
        let canvas = try OffscreenCanvas(size: size, scale: renderer.metrics.scale)
        renderer.draw(
            rows: harness.view.rows, in: canvas.context, clip: CGRect(origin: .zero, size: size), cursor: nil,
            markedText: nil
        )
        let width = Int((size.width * renderer.metrics.scale).rounded())
        let height = Int((size.height * renderer.metrics.scale).rounded())
        return (0 ..< height).flatMap { y in (0 ..< width).map { canvas.pixel(x: $0, y: y) } }
    }
}
