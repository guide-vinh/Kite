import AppKit
import Foundation
import SwiftTerm
@testable import TerminalKit
import Testing

/// Engine: SwiftTerm. `ệ` as sent by programs, precomposed (NFC) and decomposed in both mark orders (NFD): one cell,
/// the same letter, selected and copied as sent, found by find. Decomposed file names as `ls` prints them.
@MainActor
struct SwiftTermVietnameseDisplayTests {
    nonisolated static let forms = ["\u{1EC7}", "e\u{0323}\u{0302}", "e\u{0302}\u{0323}"]
    /// A file name as HFS+/`NSString.fileSystemRepresentation` decomposes it.
    private static let decomposedFileName = "Tie\u{0302}\u{0301}ng Vie\u{0323}\u{0302}t.txt"
    private static let frame = NSRect(x: 0, y: 0, width: 200, height: 60)

    @Test(arguments: forms)
    func aLetterTakesOneCellWhateverItsForm(form: String) throws {
        let harness = try TerminalInputHarness(mode: .legacy)
        harness.feed(form + "x")
        let terminal = harness.view.getTerminal()
        #expect(terminal.getCursorLocation().x == 2)
        let cell = try #require(terminal.getCharacter(col: 0, row: 0))
        #expect(cell == Character(form), "canonically the same letter")
        #expect(terminal.getCharacter(col: 1, row: 0) == "x")
    }

    @Test(arguments: forms)
    func selectAllCopiesTheLetterAsSent(form: String) throws {
        let harness = try TerminalInputHarness(mode: .legacy)
        harness.feed(form + "x")
        harness.view.selectAll()
        let copied = try #require(harness.view.getSelection())
        let trimmed = copied.trimmingCharacters(in: .whitespacesAndNewlines)
        #expect(Array(trimmed.unicodeScalars) == Array((form + "x").unicodeScalars))
    }

    @Test(arguments: forms, forms)
    func findMatchesTheLetterInAnyForm(fed: String, query: String) throws {
        let harness = try TerminalInputHarness(mode: .legacy)
        harness.feed("ab" + fed + "c")
        #expect(harness.view.findNext(query, scrollToResult: false), "query \(Array(query.unicodeScalars))")
        let selected = try #require(harness.view.getSelection())
        #expect(selected.trimmingCharacters(in: .whitespacesAndNewlines) == Character(fed).description)
    }

    @Test func aDecomposedFileNameFromLsKeepsItsLettersAndCellCount() throws {
        let harness = try TerminalInputHarness(mode: .legacy)
        harness.view.feed(byteArray: Array(Self.decomposedFileName.utf8)[...])
        #expect(harness.view.getTerminal().getCursorLocation().x == Self.decomposedFileName.count)
        #expect(harness.screenLine() == Self.decomposedFileName.precomposedStringWithCanonicalMapping)
    }

    /// The same pixels whatever the form, so a decomposed letter draws like the precomposed one.
    @Test(.tags(.rendering), .runsRendering, arguments: forms.dropFirst())
    func decomposedDrawsLikePrecomposed(form: String) throws {
        let reference = try Self.pixels(of: "\u{1EC7}")
        #expect(try Self.pixels(of: form) == reference)
        #expect(try Self.pixels(of: "e") != reference, "the render shows the letter")
    }

    private static func pixels(of text: String) throws -> Data {
        let harness = try TerminalInputHarness(mode: .legacy)
        harness.window.setContentSize(frame.size)
        harness.view.frame = frame
        harness.feed("a" + text + "b")
        let view = harness.view
        let rep = try #require(view.bitmapImageRepForCachingDisplay(in: view.bounds))
        view.cacheDisplay(in: view.bounds, to: rep)
        return try #require(rep.tiffRepresentation)
    }
}
