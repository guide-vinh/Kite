#if KITE_TERMINAL_RECORDER
    import Darwin
    import Foundation
    @testable import TerminalKit
    import Testing

    /// The live recorder end to end (brief T16 A3): a real `PseudoTerminal` with the recorder configuration bound for
    /// its `start`, and the file read back with the test target's `.termrec` decoder. Recorder build only.
    /// Every wait is woken by its event (output, `onExit`, the recorder's `onFinished`); the suite's time limit is
    /// only the hang guard.
    @Suite("TerminalRecorder session", .timeLimit(ObservedChange.hangGuard))
    struct TerminalRecorderSessionTests {
        private static let resized = PTYWindowSize(rows: 30, columns: 100)
        private static let typed = Array("abc\n".utf8)
        private static let script = "printf 'ready\\n'; read x; printf 'got-%s\\n' \"$x\""
        /// Writes about 4 KB of output, far more than the small cap below.
        private static let floodScript = "i=0; while [ $i -lt 400 ]; do printf 'line %s\\n' $i; i=$((i+1)); done"
        private static let smallCap = 2048
        private static let ownerReadWrite: mode_t = 0o600

        @Test func recordsOutputInputResizeAndEnd() async throws {
            let environment = try await PTYTestEnvironment()
            defer { environment.removeDirectory() }
            let folder = try TerminalRecorderTestFolder(in: environment.directory)
            let recorder = PseudoTerminalRecorder()
            let request = try await environment.shellCommand(Self.script)
            var pid: pid_t = 0
            try await TerminalRecorderConfiguration.$override.withValue(folder.configuration()) {
                try await recorder.runAwaitingExit(request) { terminal in
                    pid = terminal.pid
                    try #require(await recorder.awaitOutput("ready"))
                    try terminal.resize(Self.resized)
                    try terminal.write(Self.typed)
                    try #require(await recorder.awaitOutput("got-abc"))
                    try #require(await recorder.awaitExit())
                }
            }
            let file = try #require(try await folder.finishedRecording())
            #expect(file.lastPathComponent.hasSuffix("-\(pid).termrec"))
            #expect(TerminalRecorderTestFolder.permissions(of: file) == Self.ownerReadWrite)
            let recording = try TermRecordingDecoder.decode(String(contentsOf: file, encoding: .utf8))
            #expect(recording.formatVersion == TermRecording.version2)
            #expect(recording.program == TerminalRecorderLines.program)
            #expect(recording.size == TermRecordingSize(rows: 24, columns: 80))
            #expect(recording.resizes == [TermRecordingSize(rows: 30, columns: 100)])
            #expect(recording.inputBytes == Self.typed)
            let output = String(decoding: recording.outputBytes, as: UTF8.self)
            #expect(output.contains("ready"))
            #expect(output.contains("got-abc"))
        }

        @Test func noRecordingWhenTheFolderIsMissing() async throws {
            let environment = try await PTYTestEnvironment()
            defer { environment.removeDirectory() }
            let missing = environment.directory.appending(path: "missing", directoryHint: .isDirectory)
            let configuration = TerminalRecorderTestFolder.configuration(directory: missing.path(percentEncoded: false))
            let recorder = PseudoTerminalRecorder()
            let request = try await environment.shellCommand("printf 'done\\n'")
            try await TerminalRecorderConfiguration.$override.withValue(configuration) {
                try await recorder.runAwaitingExit(request) { _ in
                    try #require(await recorder.awaitOutput("done"))
                    try #require(await recorder.awaitExit())
                }
            }
            #expect(!FileManager.default.fileExists(atPath: missing.path(percentEncoded: false)))
            let leftovers = try FileManager.default.contentsOfDirectory(atPath: environment.directory.path())
                .filter { $0.hasSuffix(".termrec") }
            #expect(leftovers.isEmpty)
        }

        @Test func sizeCapStopsTheRecording() async throws {
            let environment = try await PTYTestEnvironment()
            defer { environment.removeDirectory() }
            let folder = try TerminalRecorderTestFolder(in: environment.directory)
            let recorder = PseudoTerminalRecorder()
            let request = try await environment.shellCommand(Self.floodScript)
            try await TerminalRecorderConfiguration.$override
                .withValue(folder.configuration(maxRecordingBytes: Self.smallCap)) {
                    try await recorder.runAwaitingExit(request) { _ in
                        try #require(await recorder.awaitOutput("line 399"))
                        try #require(await recorder.awaitExit())
                    }
                }
            let file = try #require(try await folder.finishedRecording())
            let text = try String(contentsOf: file, encoding: .utf8)
            #expect(text.utf8.count <= Self.smallCap)
            let recording = try TermRecordingDecoder.decode(text)
            #expect(!recording.outputBytes.isEmpty)
            #expect(recording.outputBytes.count < recorder.outputByteCount)
        }
    }
#endif
