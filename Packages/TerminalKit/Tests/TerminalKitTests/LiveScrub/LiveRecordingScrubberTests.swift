import Testing

/// The live-recording scrubber on whole recordings (brief T16 B1): widths, event boundaries, the input stream, the
/// structure check, idempotence, `verify`, and a synthetic version-2 recording of the fake identity end to end.
@Suite("Live recording scrubber")
struct LiveRecordingScrubberTests {
    private static let scrubber = LiveRecordingScrubber(secrets: FakeSecrets.identity)

    private static func recording(_ events: [TermRecordingEvent], version: String = "com.example.kite 1.0 (1)")
        -> TermRecording
    {
        TermRecording(
            program: "kite-session",
            version: version,
            size: TermRecordingSize(rows: 24, columns: 80),
            recordedDate: "2026-11-06",
            events: events,
            formatVersion: TermRecording.version2
        )
    }

    private static func output(_ milliseconds: Int, _ text: String) -> TermRecordingEvent {
        .output(milliseconds: milliseconds, bytes: Array(text.utf8))
    }

    private static func input(_ milliseconds: Int, _ text: String) -> TermRecordingEvent {
        .input(milliseconds: milliseconds, bytes: Array(text.utf8))
    }

    @Test func nonASCIIMatchesKeepScreenColumns() throws {
        let scrubber = LiveRecordingScrubber(secrets: ["Ñoño", "日本語", "Jose\u{301}"])
        let scrubbed = try scrubber.scrub(Self.recording([Self.output(0, "[Ñoño|日本語|Jose\u{301}]")]))
        #expect(scrubbed.outputBytes == Array("[xxxx|xxxxxx|xxxx]".utf8))
    }

    @Test func matchSpanningTwoEventsLandsInTheFirst() throws {
        let original = Self.recording([
            Self.output(0, "hi ja"),
            Self.output(5, "ne@example.com ok"),
            Self.output(9, "!"),
        ])
        let scrubbed = try Self.scrubber.scrub(original)
        #expect(scrubbed.events == [Self.output(0, "hi " + String(repeating: "x", count: 16)), Self.output(5, " ok"),
                                    Self.output(9, "!")])
    }

    @Test func shorterReplacementMovesTheBoundaryAndDropsAnEmptiedEvent() throws {
        let scrubber = LiveRecordingScrubber(secrets: ["日本語"])
        let wide = Array("日本語".utf8)
        let original = Self.recording([
            .output(milliseconds: 0, bytes: Array("<".utf8) + wide.prefix(4)),
            .output(milliseconds: 3, bytes: Array(wide.dropFirst(4))),
            Self.output(4, ">"),
        ])
        let scrubbed = try scrubber.scrub(original)
        #expect(scrubbed.events == [Self.output(0, "<xxxxxx"), Self.output(4, ">")])
    }

    @Test func inputStreamIsScrubbedSeparately() throws {
        let original = Self.recording([
            Self.output(0, "$ "),
            Self.input(5, "export KEY=" + FakeSecrets.anthropicKey.prefix(10)),
            Self.input(6, String(FakeSecrets.anthropicKey.dropFirst(10)) + "\r"),
            Self.output(9, "$ "),
        ])
        let scrubbed = try Self.scrubber.scrub(original)
        let key = String(repeating: "x", count: FakeSecrets.anthropicKey.utf8.count)
        #expect(scrubbed.inputBytes == Array("export KEY=\(key)\r".utf8))
        #expect(scrubbed.outputBytes == original.outputBytes)
        #expect(scrubbed.events.map(\.milliseconds) == [0, 5, 6, 9])
    }

    @Test func secretInsideASequenceIsRejected() {
        let scrubber = LiveRecordingScrubber(secrets: ["38;2;10"])
        let original = Self.recording([Self.output(0, "\u{1B}[38;2;10;20;30mhi\u{1B}[m")])
        #expect(throws: LiveScrubError.structureChanged(.output)) {
            try scrubber.scrub(original)
        }
    }

    @Test func secretInsideAnInputSequenceIsRejected() {
        let scrubber = LiveRecordingScrubber(secrets: ["13;2"])
        let original = Self.recording([Self.input(0, "\u{1B}[13;2u")])
        #expect(throws: LiveScrubError.structureChanged(.input)) {
            try scrubber.scrub(original)
        }
    }

    @Test func verifyNamesThePatternAndTheField() {
        #expect(throws: LiveScrubError.unscrubbed(.mailAddress, .output)) {
            try Self.scrubber.verify(Self.recording([Self.output(0, "bob@mail.example.com")]))
        }
        #expect(throws: LiveScrubError.unscrubbed(.secret, .header)) {
            try Self.scrubber.verify(Self.recording([], version: "built on jane-mac"))
        }
        #expect(throws: LiveScrubError.unscrubbed(.gitHubToken, .input)) {
            try Self.scrubber.verify(Self.recording([Self.input(0, FakeSecrets.gitHubToken)]))
        }
    }

    @Test func placeholderJoiningTwoRunsIsScrubbedByTheNextPass() throws {
        let half = String(repeating: "aZ0", count: 8)
        let scrubbed = try Self.scrubber.scrub(Self.recording([Self.output(0, "\(half)Jane Example\(half) end")]))
        #expect(scrubbed.outputBytes == Array((String(repeating: "x", count: 60) + " end").utf8))
    }

    @Test func endToEndSyntheticVersion2Recording() throws {
        let original = SyntheticLiveRecording.make()
        let decoded = try TermRecordingDecoder.decode(TermRecordingEncoder.encode(original))
        #expect(throws: LiveScrubError.self) {
            try Self.scrubber.verify(decoded)
        }
        let scrubbed = try Self.scrubber.scrub(decoded)
        try Self.scrubber.verify(scrubbed)
        let text = try TermRecordingEncoder.encode(scrubbed)
        let reread = try TermRecordingDecoder.decode(text)
        #expect(reread == scrubbed)
        let everything = String(decoding: reread.outputBytes + reread.inputBytes, as: UTF8.self) + reread.version
        for secret in FakeSecrets.identity + [FakeSecrets.mailAddress, FakeSecrets.anthropicKey, "@"] {
            #expect(!everything.contains(secret))
        }
        #expect(RecordingStructure.signature(of: reread.outputBytes)
            == RecordingStructure.signature(of: original.outputBytes))
        #expect(reread.resizes == original.resizes)
    }

    @Test func scrubbingTwiceChangesNothing() throws {
        let once = try Self.scrubber.scrub(SyntheticLiveRecording.make())
        #expect(try Self.scrubber.scrub(once) == once)
    }
}
