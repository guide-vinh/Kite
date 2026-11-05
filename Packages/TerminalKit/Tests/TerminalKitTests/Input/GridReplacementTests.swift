import AppKit
import TerminalCore
@testable import TerminalKit
import Testing

/// Press-and-Hold and `replacementRange` (TE-IN-03): a range ending at the reported selection becomes Backspaces
/// before the text; any other range is ignored and the text is inserted.
@MainActor
struct GridReplacementTests {
    @Test func rangeEndingAtTheSelectionSendsBackspaceFirst() throws {
        let harness = try GridInputHarness()
        harness.view.insertText("a", replacementRange: GridInputHarness.noReplacement)
        #expect(harness.view.selectedRange() == NSRange(location: 1, length: 0))
        harness.view.insertText("â", replacementRange: NSRange(location: 0, length: 1))
        #expect(harness.bytes == [0x61, 0x7F, 0xC3, 0xA2])
        #expect(harness.view.selectedRange() == NSRange(location: 1, length: 0))
    }

    @Test func rangeNotEndingAtTheSelectionIsIgnored() throws {
        let harness = try GridInputHarness()
        harness.view.insertText("ab", replacementRange: GridInputHarness.noReplacement)
        harness.view.insertText("â", replacementRange: NSRange(location: 0, length: 1))
        #expect(harness.bytes == [0x61, 0x62, 0xC3, 0xA2])
    }

    @Test func backspaceKeyMovesTheInsertionPointBackButNotBelowZero() throws {
        let harness = try GridInputHarness()
        harness.view.insertText("ab", replacementRange: GridInputHarness.noReplacement)
        for _ in 0 ..< 3 {
            try harness.keyDown(GridInputHarness.deleteCharacter, keyCode: GridInputHarness.deleteKeyCode)
        }
        #expect(harness.bytes == [0x61, 0x62, 0x7F, 0x7F, 0x7F])
        #expect(harness.view.selectedRange() == NSRange(location: 0, length: 0))
    }

    @Test func emptyInsertSendsNothing() throws {
        let harness = try GridInputHarness()
        harness.view.insertText("", replacementRange: GridInputHarness.noReplacement)
        #expect(harness.bytes.isEmpty)
    }
}
