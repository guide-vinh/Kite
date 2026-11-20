import Foundation

/// Records a `SessionScript` headlessly on our own PTY spawn and writes a scrubbed `<name>.termrec`.
///
/// Order: clean environment and temp directory → program lookup (`SessionScript.lookup`) → setup → version line →
/// spawn at the script's size → run the steps (timestamped reads, resizes as `r` events) → wait for the exit → scrub
/// → re-check → encode → write. On any failure
/// (step timeout, exit timeout, too much output, a secret left after scrubbing) nothing is written, the master is
/// closed, and a still-running child's own process group is SIGKILLed and reaped. The recorder never answers
/// terminal queries.
struct SessionRecorder {
    /// Where `<name>.termrec` is written.
    let outputDirectory: URL
    /// The date written into the `recorded` header (date only).
    var date = Date.now
    /// Longest wait of one `.waitForOutput` step.
    var stepTimeout = RecordingTiming.stepTimeout

    /// Records `script` and returns the written file.
    @discardableResult
    func record(_ script: SessionScript) async throws -> URL {
        let environment = try SessionEnvironment(extras: script.environment)
        defer { environment.removeDirectory() }
        guard let executable = await script.lookup.executable(named: script.executableName) else {
            throw SessionRecorderError.programNotFound(script.executableName)
        }
        try await script.setup(SessionSetup(environment: environment))
        let version = try await SessionCommand.versionLine(executable, script.versionArguments, in: environment)
        let events = try await capture(script, executable: executable, environment: environment)
        let recording = TermRecording(
            program: script.program,
            version: version,
            size: script.size,
            recordedDate: Self.dateText(date),
            events: events
        )
        let secrets = RecordingSecrets.collect(
            directory: environment.directory,
            environment: environment.variables,
            program: script.lookup == .systemPath ? nil : executable
        )
        let scrubber = TermRecordingScrubber(secrets: secrets)
        let scrubbed = scrubber.scrub(recording)
        try scrubber.verify(scrubbed)
        let file = outputDirectory.appending(path: "\(script.name).\(SessionFixtures.recordingExtension)")
        try TermRecordingEncoder.encode(scrubbed).write(to: file, atomically: true, encoding: .utf8)
        return file
    }

    /// Spawns the program, runs the steps, waits for its exit; always cleans the child up.
    private func capture(
        _ script: SessionScript,
        executable: URL,
        environment: SessionEnvironment
    ) async throws -> [TermRecordingEvent] {
        let session = try RecordingPTYSession(
            environment.request(executable, arguments: script.arguments),
            size: script.size
        )
        do {
            try await run(script.steps, in: session)
            _ = try await session.waitForExit()
        } catch {
            await session.terminate()
            throw error
        }
        await session.terminate()
        return session.events
    }

    private func run(_ steps: [SessionScriptStep], in session: RecordingPTYSession) async throws {
        var searchStart = 0
        for step in steps {
            switch step {
            case let .waitForOutput(text):
                searchStart = try await session.waitForOutput(text, after: searchStart, timeout: stepTimeout)
            case let .pause(duration):
                try await session.pause(duration)
            case let .type(text):
                try session.write(Array(text.utf8))
            case let .send(bytes):
                try session.write(bytes)
            case let .resize(rows, columns):
                try session.resize(to: TermRecordingSize(rows: rows, columns: columns))
            }
        }
    }

    /// `YYYY-MM-DD` in the Gregorian calendar of the current time zone; the time zone itself is not written.
    static func dateText(_ date: Date) -> String {
        let formatter = DateFormatter()
        formatter.calendar = Calendar(identifier: .gregorian)
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.dateFormat = "yyyy-MM-dd"
        return formatter.string(from: date)
    }
}
