import AppKit
import Foundation
import TerminalCore
import TerminalInputFixtures
@testable import TerminalKit
import Testing

/// Engine: Kite terminal (`TerminalGridView` in a window, as first responder; bytes recorded at `onInput`).
/// Paths: OpenKey backspace-replace (`keyDown` with Backspace and Unicode-string events, both event builders), and the
/// macOS input methods' marked text and replacement range (`NSTextInputClient`, plain and attributed arguments).
@MainActor
@Suite(.mainActorHeavy)
struct GridVietnameseTypingTests {
    private static let none = GridInputHarness.noReplacement
    /// Alternate screen, application cursor keys and bracketed paste, as a full-screen editor turns them on.
    private static let fullScreenModes = "\u{1B}[?1049h\u{1B}[?1h\u{1B}[?2004h"
    private static let clearScreen = "\u{1B}[2J\u{1B}[H"
    private static let escape: UInt8 = 0x1B

    private static func screenLine(_ harness: GridInputHarness) throws -> String {
        try GridMouseHarness.text(of: #require(harness.view.rows.first))
    }

    private static func echo(_ harness: GridInputHarness, editor: inout LineEditorEcho, from sent: Int) -> Int {
        harness.feed(editor.consume(Array(harness.bytes.dropFirst(sent))))
        return harness.bytes.count
    }

    @Test(arguments: VietnameseTypingFixture.runs)
    func openKeyInTheShellSendsExactBytesAndLeavesTheWord(run: VietnameseTypingRun) throws {
        for builder in IMEEventBuilder.allCases {
            let harness = try GridInputHarness()
            try harness.play(run.steps, builder: builder)
            #expect(harness.bytes == run.bytes, "\(builder)")
            var editor = LineEditorEcho()
            _ = Self.echo(harness, editor: &editor, from: 0)
            #expect(try Self.screenLine(harness) == run.word, "\(builder)")
        }
    }

    @Test(arguments: VietnameseTypingFixture.runs)
    func openKeyInAFullScreenProgramSendsOnlyTextAndDeletes(run: VietnameseTypingRun) throws {
        for builder in IMEEventBuilder.allCases {
            let harness = try GridInputHarness()
            harness.feed(Self.fullScreenModes)
            try harness.play(run.steps, builder: builder)
            #expect(harness.bytes == run.bytes, "\(builder)")
            #expect(!harness.bytes.contains(Self.escape), "\(builder)")
        }
    }

    @Test(arguments: VietnameseTypingFixture.words, [false, true])
    func markedTextReachesTheShellOnlyWhenCommitted(word: String, attributed: Bool) throws {
        let harness = try GridInputHarness()
        for length in 1 ... word.count {
            let text = String(word.prefix(length))
            let selection = NSRange(location: text.utf16.count, length: 0)
            harness.view.setMarkedText(
                attributed ? NSAttributedString(string: text) : text,
                selectedRange: selection,
                replacementRange: Self.none
            )
            #expect(harness.bytes.isEmpty)
        }
        harness.view.insertText(attributed ? NSAttributedString(string: word) : word, replacementRange: Self.none)
        harness.view.unmarkText()
        #expect(harness.bytes == Array(word.utf8))
        #expect(!harness.view.hasMarkedText())
    }

    /// A method that replaces the letter it just typed through `replacementRange`, as Press-and-Hold does.
    @Test func replacementRangeChainEndsWithTheStackedLetter() throws {
        let harness = try GridInputHarness()
        var editor = LineEditorEcho()
        harness.view.insertText("e", replacementRange: Self.none)
        var sent = Self.echo(harness, editor: &editor, from: 0)
        for letter in ["ê", "ệ"] {
            let cursor = harness.view.selectedRange().location
            harness.view.insertText(letter, replacementRange: NSRange(location: cursor - 1, length: 1))
            sent = Self.echo(harness, editor: &editor, from: sent)
        }
        let delete = [VietnameseTypingFixture.delete]
        #expect(harness.bytes == Array("e".utf8) + delete + Array("ê".utf8) + delete + Array("ệ".utf8))
        #expect(String(editor.line) == "ệ")
    }

    /// The shell's echo may be cut anywhere by a read of the PTY, inside a letter or between a letter and its marks.
    @Test(arguments: VietnameseTypingFixture.runs)
    func echoSplitAtEveryByteLeavesTheWord(run: VietnameseTypingRun) throws {
        var editor = LineEditorEcho()
        let echo = Array(editor.consume(run.bytes).utf8)
        let harness = try GridInputHarness()
        for split in 0 ... echo.count {
            harness.feed(Self.clearScreen)
            harness.engine.feed(Array(echo[..<split]))
            harness.engine.feed(Array(echo[split...]))
            harness.view.renderNextFrame()
            #expect(try Self.screenLine(harness) == run.word, "split at \(split)")
        }
    }
}
