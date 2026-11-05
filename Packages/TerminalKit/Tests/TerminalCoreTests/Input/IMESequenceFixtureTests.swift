import TerminalCore
import TerminalInputFixtures
import Testing

/// TE-IN-02 fixture checks: the 48 step-10 runs are all present, their literal bytes match their steps, and
/// `KeyEncoder` replays them byte for byte with the default options.
struct IMESequenceFixtureTests {
    // MARK: Test-only derivations (independent of the code under test)

    /// UTF-8 of each text, 0x7F per Backspace.
    private static func derivedBytes(_ steps: [IMEStep]) -> [UInt8] {
        steps.flatMap { step -> [UInt8] in
            switch step {
            case let .physical(text, _), let .synthetic(text): Array(text.utf8)
            case let .backspace(count): Array(repeating: 0x7F, count: count)
            }
        }
    }

    /// Each step as the key events round B's view hands the encoder: text keys carry their text, key code unused.
    private static func keyEvents(_ steps: [IMEStep]) -> [KeyEvent] {
        steps.flatMap { step -> [KeyEvent] in
            switch step {
            case let .physical(text, _), let .synthetic(text): textEvent(text)
            case let .backspace(count): Array(repeating: KeyEvent(key: .backspace), count: count)
            }
        }
    }

    private static func textEvent(_ text: String, _ modifiers: KeyModifiers = []) -> [KeyEvent] {
        guard let base = text.first else {
            return []
        }
        return [KeyEvent(key: .character(base), modifiers: modifiers, text: text)]
    }

    private static func replay(_ events: [KeyEvent]) -> [UInt8] {
        events.flatMap { KeyEncoder.encode($0, options: .default) }
    }

    // MARK: The 48 push runs

    @Test func fortyEightEntriesWithUniqueNames() {
        let entries = IMESequenceFixture.entries
        #expect(entries.count == 48)
        #expect(Set(entries.map(\.name)).count == entries.count)
    }

    @Test func everyCombinationIsPresentExactlyOnce() {
        var seen: [String: Int] = [:]
        for entry in IMESequenceFixture.entries {
            let key = "\(entry.run.restore)|\(entry.run.fixBrowser)|\(entry.mode)|\(entry.builder)"
            seen[key, default: 0] += 1
        }
        let expectedCount = IMERestoreForm.allCases.count * 2 * IMEKeyboardMode.allCases.count
            * IMEEventBuilder.allCases.count
        #expect(seen.count == expectedCount)
        #expect(seen.values.allSatisfy { $0 == 1 })
    }

    @Test(arguments: IMESequenceFixture.entries)
    func nameDescribesTheEntry(entry: IMEFixtureEntry) {
        let fix = entry.run.fixBrowser ? "fixBrowser" : "plain"
        let rawName = "push.\(entry.run.restore.rawValue).\(fix).\(entry.mode.rawValue).\(entry.builder.rawValue)"
        #expect(entry.name == rawName)
    }

    @Test func eightDistinctPushRuns() {
        let runs = IMESequenceFixture.pushRuns
        #expect(runs.count == 8)
        let keys = Set(runs.map { "\($0.restore)|\($0.fixBrowser)" })
        #expect(keys.count == 8)
    }

    @Test(arguments: IMESequenceFixture.entries)
    func literalBytesMatchTheSteps(entry: IMEFixtureEntry) {
        #expect(Self.derivedBytes(entry.run.steps) == entry.run.bytes)
    }

    @Test(arguments: IMESequenceFixture.entries)
    func encoderReplaysTheRun(entry: IMEFixtureEntry) {
        #expect(Self.replay(Self.keyEvents(entry.run.steps)) == entry.run.bytes)
    }

    /// The run ends in "git push " on a line editor: spot-check the literal bytes of one run as text.
    @Test func plainRunReadsAsTypedText() {
        let bytes = IMESequenceFixture.wholeWordPlain.bytes
        #expect(String(decoding: bytes, as: UTF8.self) == "git pu\u{7F}ú\u{7F}\u{7F}push ")
    }

    // MARK: Brief sequences

    @Test func briefSequencesHaveUniqueNames() {
        let sequences = IMESequenceFixture.briefSequences
        #expect(sequences.count == 10)
        #expect(Set(sequences.map(\.name)).count == sequences.count)
    }

    /// The bytes each input kind should produce, derived without the encoder.
    private static func derivedBytes(_ input: IMEBriefInput) -> [UInt8] {
        switch input {
        case let .steps(steps): derivedBytes(steps)
        case let .shiftedKey(text), let .attributedInsert(text): Array(text.utf8)
        case let .markedTextCommit(_, commit): Array(commit.utf8)
        case let .pressAndHold(typed, replacement): Array(typed.utf8) + [0x7F] + Array(replacement.utf8)
        }
    }

    /// The key events round B's view hands the encoder for each input kind (marked text sends only the commit).
    private static func keyEvents(_ input: IMEBriefInput) -> [KeyEvent] {
        switch input {
        case let .steps(steps): keyEvents(steps)
        case let .shiftedKey(text): textEvent(text, .shift)
        case let .attributedInsert(text): textEvent(text)
        case let .markedTextCommit(_, commit): textEvent(commit)
        case let .pressAndHold(typed, replacement):
            textEvent(typed) + [KeyEvent(key: .backspace)] + textEvent(replacement)
        }
    }

    @Test(arguments: IMESequenceFixture.briefSequences)
    func briefLiteralBytesMatchTheInput(sequence: IMEBriefSequence) {
        #expect(Self.derivedBytes(sequence.input) == sequence.bytes)
    }

    @Test(arguments: IMESequenceFixture.briefSequences)
    func encoderReplaysTheBriefSequence(sequence: IMEBriefSequence) {
        #expect(Self.replay(Self.keyEvents(sequence.input)) == sequence.bytes)
    }
}
