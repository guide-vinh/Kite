import Foundation
import Testing

/// The recorder against a real PTY with the system `sh` only (no external program). Writes into a temp directory,
/// never into the fixtures.
@Suite("Session recorder")
struct SessionRecorderTests {
    private static let readyMarker = "kite-probe-ready"
    private static let doneMarker = "kite-probe-done"
    private static let homeLabel = "home="
    /// Step timeout of the timeout test; short so the test stays fast.
    private static let shortStepTimeout: Duration = .milliseconds(500)
    /// Prints `$HOME` and a marker, waits for a line of input, then prints the terminal size and a second marker.
    private static let probe = """
    printf '\(homeLabel)%s\\n' "$HOME"; echo \(readyMarker); read reply; stty size; echo \(doneMarker)
    """

    private static var probeScript: SessionScript {
        SessionScript(
            name: "shell-probe",
            program: "sh",
            executableName: "sh",
            arguments: ["-c", probe],
            steps: [
                .waitForOutput(readyMarker),
                .resize(to: RecordingLimits.resizedSize),
                .type(SessionScriptCatalog.enter),
                .waitForOutput(doneMarker),
            ]
        )
    }

    @Test func recordsResizeAndScrubsTheTempHome() async throws {
        let outputDirectory = FileManager.default.temporaryDirectory
            .appending(path: "SessionRecorderTests-\(UUID().uuidString)", directoryHint: .isDirectory)
        try FileManager.default.createDirectory(at: outputDirectory, withIntermediateDirectories: true)
        defer {
            // Best effort cleanup of the test's own temp directory.
            try? FileManager.default.removeItem(at: outputDirectory)
        }
        let file = try await SessionRecorder(outputDirectory: outputDirectory).record(Self.probeScript)
        #expect(file.lastPathComponent == "shell-probe.termrec")
        let recording = try TermRecordingDecoder.decode(String(contentsOf: file, encoding: .utf8))
        let output = String(decoding: recording.outputBytes, as: UTF8.self)
        let resized = RecordingLimits.resizedSize
        #expect(recording.program == "sh")
        #expect(recording.size == RecordingLimits.defaultSize)
        #expect(output.contains(Self.readyMarker) && output.contains(Self.doneMarker))
        #expect(output.contains("\(resized.rows) \(resized.columns)"), "stty size must report the new size")
        #expect(recording.resizes == [resized])
        let times = recording.events.map(\.milliseconds)
        #expect(times == times.sorted())
        try expectNoTempPath(in: output)
        #expect(output.contains(Self.homeLabel + String(repeating: "x", count: 8)), "HOME must be scrubbed in place")
    }

    @Test func missingProgramFailsWithoutWriting() async throws {
        var script = Self.probeScript
        script.executableName = "kite-no-such-program"
        await #expect(throws: SessionRecorderError.programNotFound("kite-no-such-program")) {
            try await SessionRecorder(outputDirectory: FileManager.default.temporaryDirectory).record(script)
        }
    }

    @Test func stepTimeoutKillsTheChildAndFails() async throws {
        var script = Self.probeScript
        script.arguments = ["-c", "read reply"]
        script.steps = [.waitForOutput("never printed")]
        var recorder = SessionRecorder(outputDirectory: FileManager.default.temporaryDirectory)
        recorder.stepTimeout = Self.shortStepTimeout
        await #expect(throws: SessionRecorderError.outputTimedOut("never printed")) {
            try await recorder.record(script)
        }
    }

    /// Neither the temp directory (as given or as its real path) nor any user-path fragment is in the output.
    private func expectNoTempPath(in output: String) throws {
        let temporary = FileManager.default.temporaryDirectory.path(percentEncoded: false)
        let realTemporary = try #require(realpath(temporary, nil))
        defer { free(realTemporary) }
        for fragment in [temporary, String(cString: realTemporary)] + TermRecordingScrubber.forbiddenFragments {
            #expect(!output.contains(fragment), "output contains a temp or user path")
        }
    }
}
