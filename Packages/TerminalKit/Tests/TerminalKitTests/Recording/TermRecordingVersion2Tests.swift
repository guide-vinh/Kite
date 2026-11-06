import Foundation
import Testing

/// `.termrec` version 2 (brief T16 A2): version 1 plus `i` input events. Synthetic text only.
@Suite("TermRecording version 2")
struct TermRecordingVersion2Tests {
    private static let resized = TermRecordingSize(rows: 30, columns: 100)

    private static let live = TermRecording(
        program: "kite-session",
        version: "com.example.kite 0.0-test",
        size: TermRecordingSize(rows: 24, columns: 80),
        recordedDate: "2026-11-06",
        events: [
            .output(milliseconds: 0, bytes: Array("$ ".utf8)),
            .input(milliseconds: 5, bytes: Array("ls\r".utf8)),
            .resize(milliseconds: 9, size: resized),
            .input(milliseconds: 12, bytes: Array("\u{1B}[13;2u".utf8)),
            .output(milliseconds: 20, bytes: Array("a b\r\n".utf8)),
        ],
        formatVersion: TermRecording.version2
    )

    private static let liveText = """
    KITE-TERMREC 2
    program kite-session
    version com.example.kite 0.0-test
    size 24x80
    recorded 2026-11-06
    events
    o 0 JCA=
    i 5 bHMN
    r 9 30x100
    i 12 G1sxMzsydQ==
    o 20 YSBiDQo=
    end

    """

    /// `live` without its input events, as a version-1 recording.
    private static var outputOnly: TermRecording {
        var recording = live
        recording.events = live.events.filter {
            if case .input = $0 {
                false
            } else {
                true
            }
        }
        recording.formatVersion = TermRecording.version1
        return recording
    }

    @Test func encodesTheExactVersion2Text() throws {
        #expect(try TermRecordingEncoder.encode(Self.live) == Self.liveText)
    }

    @Test func roundTripKeepsInputEvents() throws {
        let decoded = try TermRecordingDecoder.decode(Self.liveText)
        #expect(decoded == Self.live)
        #expect(decoded.formatVersion == TermRecording.version2)
        #expect(decoded.inputBytes == Array("ls\r\u{1B}[13;2u".utf8))
        #expect(decoded.outputBytes == Array("$ a b\r\n".utf8))
        #expect(decoded.resizes == [Self.resized])
    }

    @Test func version1TextDecodesAsVersion1WithoutInput() throws {
        let decoded = try TermRecordingDecoder.decode(TermRecordingEncoder.encode(Self.outputOnly))
        #expect(decoded.formatVersion == TermRecording.version1)
        #expect(decoded.inputBytes.isEmpty)
        #expect(decoded == Self.outputOnly)
    }

    @Test func inputLineInVersion1IsRejected() {
        let text = Self.liveText.replacingOccurrences(of: "KITE-TERMREC 2", with: "KITE-TERMREC 1")
        #expect(throws: TermRecordingError.inputInVersion1(line: 8)) {
            try TermRecordingDecoder.decode(text)
        }
    }

    @Test func emptyInputPayloadIsRejected() {
        let text = Self.liveText.replacingOccurrences(of: "i 5 bHMN", with: "i 5 ")
        #expect(throws: TermRecordingError.emptyInput(line: 8)) {
            try TermRecordingDecoder.decode(text)
        }
    }

    @Test func emptyInputEventsAreLeftOutWhenEncoding() throws {
        var recording = Self.live
        recording.events.insert(.input(milliseconds: 5, bytes: []), at: 1)
        #expect(try TermRecordingEncoder.encode(recording) == Self.liveText)
    }

    @Test func encodingInputInAVersion1RecordingFails() {
        var recording = Self.live
        recording.formatVersion = TermRecording.version1
        #expect(throws: TermRecordingError.inputEventInVersion1Recording) {
            try TermRecordingEncoder.encode(recording)
        }
    }

    @Test func encodingAnUnsupportedVersionFails() {
        var recording = Self.outputOnly
        recording.formatVersion = 3
        #expect(throws: TermRecordingError.unsupportedVersion("3")) {
            try TermRecordingEncoder.encode(recording)
        }
    }

    /// Existing callers (screen replay, parser replay, scrubber) ignore input events: the result is the same as for
    /// the recording without them.
    @Test func existingCallersIgnoreInputEvents() {
        let withInput = ScreenReplayRunner.run(Self.live, chunking: .asRecorded)
        let withoutInput = ScreenReplayRunner.run(Self.outputOnly, chunking: .asRecorded)
        #expect(withInput.snapshots == withoutInput.snapshots)
        #expect(withInput.replies == withoutInput.replies)

        let actions = TermRecordingReplayer(recording: Self.live).actions(chunking: .asRecorded).actions
        let expected = TermRecordingReplayer(recording: Self.outputOnly).actions(chunking: .asRecorded).actions
        #expect(actions == expected)

        let scrubber = TermRecordingScrubber(secrets: ["kite"])
        let scrubbed = scrubber.scrub(Self.live)
        #expect(scrubbed.inputBytes == Self.live.inputBytes)
        #expect(scrubbed.outputBytes == Self.live.outputBytes)
        #expect(scrubbed.events.count == Self.live.events.count)
    }
}
