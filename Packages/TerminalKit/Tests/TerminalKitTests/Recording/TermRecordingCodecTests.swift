import Foundation
import Testing

@Suite("TermRecording codec")
struct TermRecordingCodecTests {
    private static let small = TermRecording(
        program: "vim",
        version: "VIM - Vi IMproved 9.1",
        size: TermRecordingSize(rows: 24, columns: 80),
        recordedDate: "2026-11-05",
        events: [
            .output(milliseconds: 0, bytes: Array("\u{1B}[?1049h".utf8)),
            .output(milliseconds: 12, bytes: Array("hi".utf8)),
            .resize(milliseconds: 1500, size: TermRecordingSize(rows: 30, columns: 100)),
            .output(milliseconds: 1504, bytes: [0x00, 0xFF, 0x1B]),
        ]
    )

    @Test func encodesTheExactText() throws {
        let expected = """
        KITE-TERMREC 1
        program vim
        version VIM - Vi IMproved 9.1
        size 24x80
        recorded 2026-11-05
        events
        o 0 G1s/MTA0OWg=
        o 12 aGk=
        r 1500 30x100
        o 1504 AP8b
        end

        """
        #expect(try TermRecordingEncoder.encode(Self.small) == expected)
    }

    @Test func roundTripKeepsEveryEvent() throws {
        let decoded = try TermRecordingDecoder.decode(TermRecordingEncoder.encode(Self.small))
        #expect(decoded == Self.small)
        #expect(decoded.resizes == [TermRecordingSize(rows: 30, columns: 100)])
        #expect(decoded.outputBytes == Array("\u{1B}[?1049hhi".utf8) + [0x00, 0xFF, 0x1B])
    }

    @Test func roundTripOfARecordingWithoutEvents() throws {
        var recording = Self.small
        recording.events = []
        #expect(try TermRecordingDecoder.decode(TermRecordingEncoder.encode(recording)) == recording)
    }

    /// Policy: empty output chunks carry nothing to replay, so the encoder leaves them out.
    @Test func emptyOutputChunksAreLeftOut() throws {
        var recording = Self.small
        recording.events.insert(.output(milliseconds: 12, bytes: []), at: 2)
        let decoded = try TermRecordingDecoder.decode(TermRecordingEncoder.encode(recording))
        #expect(decoded == Self.small)
    }

    @Test(arguments: ["program", "version", "recorded"])
    func headerValueWithANewlineIsRejected(field: String) {
        var recording = Self.small
        switch field {
        case "program": recording.program = "vim\nsize 1x1"
        case "version": recording.version = "9.1\r"
        default: recording.recordedDate = "2026-11-05\n"
        }
        #expect(throws: TermRecordingError.newlineInHeader(field: field)) {
            try TermRecordingEncoder.encode(recording)
        }
    }

    @Test func sizeParsingRejectsZeroAndNonNumericParts() {
        #expect(TermRecordingSize(text: "24x80") == TermRecordingSize(rows: 24, columns: 80))
        for text in ["0x80", "24x0", "24x", "x80", "ax80", "24x80x1", "70000x80", "24 80", ""] {
            #expect(TermRecordingSize(text: text) == nil, "\(text)")
        }
    }
}
