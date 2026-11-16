import AppKit
import Foundation
import TerminalInputFixtures
@testable import TerminalKit
import Testing

/// Engine: SwiftTerm (`KiteTerminalView` in a window, as first responder; bytes recorded at the session's delegate).
/// Paths: OpenKey backspace-replace (`keyDown` with Backspace and Unicode-string events, both event builders), and the
/// macOS input methods' marked text and replacement range (`NSTextInputClient`, plain and attributed arguments).
@MainActor
@Suite(.mainActorHeavy)
struct SwiftTermVietnameseTypingTests {
    private static let noReplacement = NSRange(location: NSNotFound, length: 0)
    /// Alternate screen, application cursor keys and bracketed paste, as a full-screen editor turns them on.
    private static let fullScreenModes = "\u{1B}[?1049h\u{1B}[?1h\u{1B}[?2004h"
    private static let clearScreen = "\u{1B}[2J\u{1B}[H"

    private static func openKeySteps(_ run: VietnameseTypingRun) -> [OpenKeyStep] {
        run.steps.map { step in
            switch step {
            case let .physical(text, keyCode): .physical(text, keyCode: keyCode)
            case let .synthetic(text): .synthetic(text)
            case let .backspace(count): .backspace(count)
            }
        }
    }

    @Test(arguments: VietnameseTypingFixture.runs)
    func openKeyInTheShellSendsExactBytesAndLeavesTheWord(run: VietnameseTypingRun) throws {
        for mode in TerminalKeyboardMode.plainTextModes {
            for builder in KeyEventBuilder.allCases {
                let harness = try TerminalInputHarness(mode: mode)
                try harness.play(Self.openKeySteps(run), builder: builder)
                #expect(harness.bytes == run.bytes, "\(mode) \(builder)")
                #expect(harness.echoedScreenLine().screen == run.word, "\(mode) \(builder)")
            }
        }
    }

    @Test(arguments: VietnameseTypingFixture.runs)
    func openKeyInAFullScreenProgramSendsOnlyTextAndDeletes(run: VietnameseTypingRun) throws {
        for builder in KeyEventBuilder.allCases {
            let harness = try TerminalInputHarness(mode: .legacy)
            harness.feed(Self.fullScreenModes)
            try harness.play(Self.openKeySteps(run), builder: builder)
            #expect(harness.bytes == run.bytes, "\(builder)")
            #expect(!harness.bytes.contains(TerminalInputHarness.escape), "\(builder)")
        }
    }

    @Test(arguments: VietnameseTypingFixture.words, [false, true])
    func markedTextReachesTheShellOnlyWhenCommitted(word: String, attributed: Bool) throws {
        let harness = try TerminalInputHarness(mode: .legacy)
        for length in 1 ... word.count {
            let text = String(word.prefix(length))
            let selection = NSRange(location: text.utf16.count, length: 0)
            harness.view.setMarkedText(
                attributed ? NSAttributedString(string: text) : text,
                selectedRange: selection,
                replacementRange: Self.noReplacement
            )
            #expect(harness.bytes.isEmpty)
        }
        harness.view.insertText(
            attributed ? NSAttributedString(string: word) : word,
            replacementRange: Self.noReplacement
        )
        harness.view.unmarkText()
        #expect(harness.bytes == Array(word.utf8))
        #expect(harness.echoedScreenLine().screen == word)
    }

    /// A method that replaces the letter it just typed through `replacementRange`, as Press-and-Hold does.
    @Test func replacementRangeChainEndsWithTheStackedLetter() throws {
        let harness = try TerminalInputHarness(mode: .legacy)
        var editor = LineEditorEcho()
        var sent = 0
        func echo() {
            harness.feed(editor.consume(Array(harness.bytes.dropFirst(sent))))
            sent = harness.bytes.count
        }
        harness.view.insertText("e", replacementRange: Self.noReplacement)
        echo()
        for letter in ["ê", "ệ"] {
            let cursor = harness.view.selectedRange().location
            harness.view.insertText(letter, replacementRange: NSRange(location: cursor - 1, length: 1))
            echo()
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
        let harness = try TerminalInputHarness(mode: .legacy)
        for split in 0 ... echo.count {
            harness.feed(Self.clearScreen)
            harness.view.feed(byteArray: echo[..<split])
            harness.view.feed(byteArray: echo[split...])
            #expect(harness.screenLine() == run.word, "split at \(split)")
        }
    }
}
