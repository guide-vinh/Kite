import AppKit
import TerminalCore
import TerminalInputFixtures
@testable import TerminalKit
import Testing

/// TE-IN-02 (hard): step 10's OpenKey/Telex runs and brief sequences, replayed through the real `TerminalGridView`
/// with real `NSEvent`s (`keyDown` → `interpretKeyEvents` → `NSTextInputClient`), give exactly the fixture's literal
/// bytes (`TerminalInputFixtures`, shared with `TerminalCoreTests`).
@MainActor
@Suite(.mainActorHeavy)
struct GridIMEReplayTests {
    @Test func fixtureHasFortyEightRunsAndTenBriefSequences() {
        #expect(IMESequenceFixture.entries.count == 48)
        #expect(IMESequenceFixture.briefSequences.count == 10)
    }

    @Test(arguments: IMESequenceFixture.entries)
    func pushRunGivesTheLiteralBytes(entry: IMEFixtureEntry) throws {
        let harness = try GridInputHarness(mode: entry.mode)
        try harness.play(entry.run.steps, builder: entry.builder)
        #expect(harness.bytes == entry.run.bytes)
    }

    @Test(arguments: IMESequenceFixture.briefSequences)
    func briefSequenceGivesTheLiteralBytes(sequence: IMEBriefSequence) throws {
        switch sequence.input {
        case let .steps(steps):
            for builder in IMEEventBuilder.allCases {
                let harness = try GridInputHarness()
                try harness.play(steps, builder: builder)
                #expect(harness.bytes == sequence.bytes, "\(builder)")
            }
        case let .shiftedKey(text):
            let harness = try GridInputHarness()
            try harness.keyDown(text, modifiers: .shift)
            #expect(harness.bytes == sequence.bytes)
        case let .markedTextCommit(marked, commit):
            let harness = try GridInputHarness()
            for text in marked {
                harness.view.setMarkedText(
                    text,
                    selectedRange: NSRange(location: text.utf16.count, length: 0),
                    replacementRange: GridInputHarness.noReplacement
                )
            }
            #expect(harness.bytes.isEmpty, "marked text is never sent")
            harness.view.insertText(commit, replacementRange: GridInputHarness.noReplacement)
            #expect(harness.bytes == sequence.bytes)
        case let .attributedInsert(text):
            let harness = try GridInputHarness()
            harness.view.insertText(NSAttributedString(string: text), replacementRange: GridInputHarness.noReplacement)
            #expect(harness.bytes == sequence.bytes)
        case let .pressAndHold(typed, replacement):
            let harness = try GridInputHarness()
            harness.view.insertText(typed, replacementRange: GridInputHarness.noReplacement)
            let range = NSRange(location: harness.view.selectedRange().location - 1, length: 1)
            harness.view.insertText(replacement, replacementRange: range)
            #expect(harness.bytes == sequence.bytes)
        }
    }
}
