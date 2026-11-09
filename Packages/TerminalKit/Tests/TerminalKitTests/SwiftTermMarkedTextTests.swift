import AppKit
import Foundation
@testable import TerminalKit
import Testing

/// Engine: SwiftTerm. Marked text during composition: shown at the cursor in SwiftTerm's overlay view, never sent,
/// cleared on commit and on cancel, and `firstRect` follows it (where the candidate window opens).
@MainActor
struct SwiftTermMarkedTextTests {
    private static let none = NSRange(location: NSNotFound, length: 0)

    private static func overlay(_ harness: TerminalInputHarness) -> NSTextView? {
        harness.view.subviews.compactMap { $0 as? NSTextView }.first
    }

    private static func mark(_ harness: TerminalInputHarness, _ text: String) {
        harness.view.setMarkedText(
            text, selectedRange: NSRange(location: text.utf16.count, length: 0), replacementRange: none
        )
    }

    /// One cell's width: SwiftTerm's optimal frame is the grid (the scroller reserves nothing in `KiteTerminalView`).
    private static func cellWidth(_ harness: TerminalInputHarness) -> CGFloat {
        harness.view.getOptimalFrameSize().width / CGFloat(harness.view.getTerminal().cols)
    }

    @Test func markedTextIsDrawnAtTheCursorAndNotSent() async throws {
        let harness = try TerminalInputHarness(mode: .legacy)
        harness.feed("\u{1B}[3;5H")
        let moved = try await TerminalTestSupport.waitUntil {
            harness.view.firstRect(forCharacterRange: NSRange(location: 0, length: 0), actualRange: nil).minX > 0
        }
        #expect(moved, "SwiftTerm moves its caret on its next display pass")
        Self.mark(harness, "tiế")
        let overlay = try #require(Self.overlay(harness))
        #expect(overlay.string == "tiế")
        let cursor = harness.view.firstRect(forCharacterRange: NSRange(location: 0, length: 0), actualRange: nil)
        let window = try #require(harness.view.window)
        let container = try #require(overlay.textContainer)
        let layout = try #require(overlay.layoutManager)
        let glyph = layout.boundingRect(forGlyphRange: NSRange(location: 0, length: 1), in: container)
        let start = window.convertToScreen(harness.view.convert(overlay.frame, to: nil)).minX + glyph.minX
        #expect(abs(start - cursor.minX) < 1, "the overlay's first line starts at the caret")
        #expect(harness.bytes.isEmpty)
        #expect(harness.screenLine().isEmpty, "not in the terminal's rows")
    }

    @Test func commitClearsTheOverlayAndSendsOnce() throws {
        let harness = try TerminalInputHarness(mode: .legacy)
        Self.mark(harness, "ệ")
        harness.view.insertText("ệ", replacementRange: Self.none)
        harness.view.unmarkText()
        #expect(Self.overlay(harness) == nil)
        #expect(!harness.view.hasMarkedText())
        #expect(harness.bytes == Array("ệ".utf8))
    }

    @Test func cancelClearsTheOverlayAndSendsNothing() throws {
        let harness = try TerminalInputHarness(mode: .legacy)
        Self.mark(harness, "ệ")
        harness.view.setMarkedText("", selectedRange: NSRange(location: 0, length: 0), replacementRange: Self.none)
        #expect(Self.overlay(harness) == nil)
        #expect(!harness.view.hasMarkedText())
        harness.view.unmarkText()
        #expect(harness.bytes.isEmpty)
    }

    @Test func firstRectMovesPastTheMarkedTextBeforeTheRangeStart() throws {
        let harness = try TerminalInputHarness(mode: .legacy)
        harness.feed("\u{1B}[3;5H")
        Self.mark(harness, "ab")
        let start = harness.view.firstRect(forCharacterRange: NSRange(location: 0, length: 0), actualRange: nil)
        let next = harness.view.firstRect(forCharacterRange: NSRange(location: 1, length: 1), actualRange: nil)
        #expect(abs(next.minX - (start.minX + Self.cellWidth(harness))) < 1)
        #expect(next.minY == start.minY)
    }

    /// A decomposed letter is one cell wide when `firstRect` counts it.
    @Test func firstRectCountsADecomposedLetterAsOneCell() throws {
        let harness = try TerminalInputHarness(mode: .legacy)
        let marked = "e\u{0323}\u{0302}b"
        Self.mark(harness, marked)
        let start = harness.view.firstRect(forCharacterRange: NSRange(location: 0, length: 0), actualRange: nil)
        let afterLetter = harness.view.firstRect(forCharacterRange: NSRange(location: 3, length: 1), actualRange: nil)
        #expect(abs(afterLetter.minX - (start.minX + Self.cellWidth(harness))) < 1)
    }
}
