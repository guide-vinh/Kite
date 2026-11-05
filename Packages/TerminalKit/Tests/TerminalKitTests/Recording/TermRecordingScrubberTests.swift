import Testing

@Suite("TermRecording scrubber")
struct TermRecordingScrubberTests {
    private static func recording(_ chunks: [String], version: String = "tool 1.0") -> TermRecording {
        TermRecording(
            program: "tool",
            version: version,
            size: TermRecordingSize(rows: 24, columns: 80),
            recordedDate: "2026-11-05",
            events: chunks.enumerated().map { .output(milliseconds: $0.offset, bytes: Array($0.element.utf8)) }
        )
    }

    private static func chunks(of recording: TermRecording) -> [String] {
        recording.events.compactMap { event in
            if case let .output(_, bytes) = event {
                return String(decoding: bytes, as: UTF8.self)
            }
            return nil
        }
    }

    @Test func singleSecretIsReplacedWithSameLengthPlaceholder() {
        let scrubber = TermRecordingScrubber(secrets: ["alice"])
        #expect(scrubber.scrub(Array("hi alice!".utf8)) == Array("hi xxxxx!".utf8))
    }

    @Test func overlappingSecretsLongestWins() {
        let scrubber = TermRecordingScrubber(secrets: ["/tmp/home", "/tmp/home/alice", "alice"])
        let scrubbed = scrubber.scrub(Array("cd /tmp/home/alice; echo alice; ls /tmp/home".utf8))
        #expect(String(decoding: scrubbed, as: UTF8.self) == "cd xxxxxxxxxxxxxxx; echo xxxxx; ls xxxxxxxxx")
        #expect(scrubber.secrets.map(\.count) == [15, 9, 5])
    }

    @Test func secretSplitAcrossTwoEventsIsCaughtAndEventLengthsKept() throws {
        let original = Self.recording(["user=ali", "ce done", "\u{1B}[H"])
        let scrubbed = TermRecordingScrubber(secrets: ["alice"]).scrub(original)
        #expect(Self.chunks(of: scrubbed) == ["user=xxx", "xx done", "\u{1B}[H"])
        #expect(scrubbed.events.map(\.milliseconds) == original.events.map(\.milliseconds))
        #expect(scrubbed.outputBytes.count == original.outputBytes.count)
        try TermRecordingScrubber(secrets: ["alice"]).verify(scrubbed)
    }

    @Test func multiByteSecretKeepsByteLength() {
        let scrubber = TermRecordingScrubber(secrets: ["Việt"])
        let original = Array("tên Việt.".utf8)
        let scrubbed = scrubber.scrub(original)
        #expect(scrubbed.count == original.count)
        #expect(!ByteSearch.contains(Array("Việt".utf8), in: scrubbed))
    }

    @Test func resizeEventsAreUntouched() {
        var original = Self.recording(["a alice", "b"])
        original.events.insert(.resize(milliseconds: 0, size: TermRecordingSize(rows: 30, columns: 100)), at: 1)
        let scrubbed = TermRecordingScrubber(secrets: ["alice"]).scrub(original)
        #expect(scrubbed.events[1] == original.events[1])
        #expect(Self.chunks(of: scrubbed) == ["a xxxxx", "b"])
    }

    @Test func emptyAndShortSecretsAreIgnored() {
        let scrubber = TermRecordingScrubber(secrets: ["", "a", "ab", "abc"])
        #expect(scrubber.secrets == [Array("abc".utf8)])
        #expect(scrubber.scrub(Array("a ab abc".utf8)) == Array("a ab xxx".utf8))
    }

    @Test func headerVersionIsScrubbed() {
        let original = Self.recording(["ok"], version: "tool 1.0 built by alice on alices-mac")
        let scrubbed = TermRecordingScrubber(secrets: ["alice", "alices-mac"]).scrub(original)
        #expect(scrubbed.version == "tool 1.0 built by xxxxx on xxxxxxxxxx")
        #expect(scrubbed.version.utf8.count == original.version.utf8.count)
    }

    @Test func verifyThrowsForASecretLeftInTheOutput() {
        let scrubber = TermRecordingScrubber(secrets: ["alice"])
        #expect(throws: TermRecordingError.unscrubbedSecret) {
            try scrubber.verify(Self.recording(["hello alice"]))
        }
    }

    @Test(arguments: ["/Users/", "/var/folders/", "/private/var/"])
    func verifyThrowsForAUserPathFragment(fragment: String) {
        let scrubber = TermRecordingScrubber(secrets: [])
        #expect(throws: TermRecordingError.unscrubbedSecret) {
            try scrubber.verify(Self.recording(["cd \(fragment)x"]))
        }
        #expect(throws: TermRecordingError.unscrubbedSecret) {
            try scrubber.verify(Self.recording(["ok"], version: "built in \(fragment)x"))
        }
    }

    @Test func verifyAcceptsAScrubbedRecording() throws {
        let scrubber = TermRecordingScrubber(secrets: ["alice", "/Users/alice"])
        let scrubbed = scrubber.scrub(Self.recording(["cd /Users/alice", "; whoami: alice"], version: "alice 1"))
        try scrubber.verify(scrubbed)
        #expect(Self.chunks(of: scrubbed) == ["cd xxxxxxxxxxxx", "; whoami: xxxxx"])
    }
}
