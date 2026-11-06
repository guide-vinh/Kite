#if KITE_LOCAL_RECORDINGS
    import Darwin
    import Foundation
    import Testing

    /// The local Claude pipelines (brief T16 B4) on a temporary folder with the synthetic fake-identity recording; part
    /// of
    /// `make test-termrec`. No real recording is read.
    @Suite("LocalClaude pipelines")
    struct LocalClaudePipelineTests {
        private static let fileName = "20261106-120000-4242.termrec"

        /// A temporary `claude` folder with `raw/` holding `recording` (when given).
        private static func folder(with recording: TermRecording?) throws -> LocalClaudeFolder {
            let root = FileManager.default.temporaryDirectory
                .appending(path: "kite-local-claude-\(UUID().uuidString)", directoryHint: .isDirectory)
            let folder = LocalClaudeFolder(root: root)
            try FileManager.default.createDirectory(at: folder.raw, withIntermediateDirectories: true)
            if let recording {
                try TermRecordingEncoder.encode(recording).write(
                    to: folder.raw.appending(path: fileName), atomically: false, encoding: .utf8
                )
            }
            return folder
        }

        private static func remove(_ folder: LocalClaudeFolder) {
            // Best-effort cleanup of the test's own temp folder; a leftover does not change the result.
            try? FileManager.default.removeItem(at: folder.root)
        }

        private static func mode(of url: URL) throws -> Int {
            let attributes = try FileManager.default.attributesOfItem(atPath: url.path(percentEncoded: false))
            return (attributes[.posixPermissions] as? Int) ?? -1
        }

        @Test func scrubThenReplayWritesOwnerOnlyFilesAndPrintsNoText() throws {
            let folder = try Self.folder(with: SyntheticLiveRecording.make())
            defer { Self.remove(folder) }
            let scrubbed = try LocalClaudeScrubPipeline.run(folder: folder, secrets: FakeSecrets.identity)
            #expect(scrubbed.map(\.file) == [Self.fileName])
            #expect(scrubbed[0].line.contains("6 output events, 5 input events, 1 resizes"))
            let scrubbedFile = folder.scrubbed.appending(path: Self.fileName)
            #expect(try Self.mode(of: scrubbedFile) == 0o600 && Self.mode(of: folder.scrubbed) == 0o700)
            try LiveRecordingScrubber(secrets: FakeSecrets.identity)
                .verify(TermRecordingDecoder.decode(String(contentsOf: scrubbedFile, encoding: .utf8)))
            let replayed = try LocalClaudeReplayPipeline.run(folder: folder, secrets: FakeSecrets.identity)
            let report = folder.reports.appending(path: "20261106-120000-4242.txt")
            #expect(try Self.mode(of: report) == 0o600)
            #expect(try String(contentsOf: report, encoding: .utf8).contains("Replay comparison: TerminalCore"))
            let console = replayed.flatMap(\.lines).joined(separator: "\n") + scrubbed[0].line
            for text in ["Welcome", "bye", "Jane", "@", FakeSecrets.secretKey] {
                #expect(!console.contains(text), "\(text)")
            }
            #expect(console.contains("pushed kitty keyboard flags: yes (flags 1 ×1)"))
        }

        @Test func missingOrEmptyVariableFails() {
            #expect(throws: LocalClaudeError.missingVariable(LocalClaudeFolder.variable)) {
                try LocalClaudeFolder.fromEnvironment([:])
            }
            #expect(throws: LocalClaudeError.missingVariable(LocalClaudeFolder.variable)) {
                try LocalClaudeFolder.fromEnvironment([LocalClaudeFolder.variable: ""])
            }
            #expect(throws: LocalClaudeError.notAFolder(LocalClaudeFolder.variable)) {
                try LocalClaudeFolder.fromEnvironment([LocalClaudeFolder.variable: "/nonexistent-kite-folder"])
            }
        }

        @Test func emptyOrMissingFoldersFailWithoutWriting() throws {
            let folder = try Self.folder(with: nil)
            defer { Self.remove(folder) }
            #expect(throws: LocalClaudeError.noRecordings(LocalClaudeFolder.rawName)) {
                try LocalClaudeScrubPipeline.run(folder: folder, secrets: [])
            }
            #expect(throws: LocalClaudeError.notAFolder(LocalClaudeFolder.scrubbedName)) {
                try LocalClaudeReplayPipeline.run(folder: folder, secrets: [])
            }
            #expect(!FileManager.default.fileExists(atPath: folder.reports.path(percentEncoded: false)))
        }

        @Test func replayRefusesAnUnscrubbedFile() throws {
            let folder = try Self.folder(with: SyntheticLiveRecording.make())
            defer { Self.remove(folder) }
            try FileManager.default.createDirectory(at: folder.scrubbed, withIntermediateDirectories: false)
            try FileManager.default.copyItem(
                at: folder.raw.appending(path: Self.fileName), to: folder.scrubbed.appending(path: Self.fileName)
            )
            #expect(throws: LocalClaudeError.unscrubbedInput(file: Self.fileName, .unscrubbed(.secret, .output))) {
                try LocalClaudeReplayPipeline.run(folder: folder, secrets: FakeSecrets.identity)
            }
        }

        @Test func scrubThatWouldBreakASequenceWritesNothing() throws {
            let folder = try Self.folder(with: SyntheticLiveRecording.make())
            defer { Self.remove(folder) }
            #expect(throws: LocalClaudeError.scrubFailed(file: Self.fileName, .structureChanged(.output))) {
                try LocalClaudeScrubPipeline.run(folder: folder, secrets: ["38;2;10"])
            }
            #expect(try FileManager.default.contentsOfDirectory(atPath: folder.scrubbed.path(percentEncoded: false))
                .isEmpty)
        }

        @Test func symlinkAtTheScrubbedNameIsRefused() throws {
            let folder = try Self.folder(with: SyntheticLiveRecording.make())
            defer { Self.remove(folder) }
            try FileManager.default.createDirectory(at: folder.scrubbed, withIntermediateDirectories: false)
            let target = folder.root.appending(path: "elsewhere.txt")
            try FileManager.default.createSymbolicLink(
                at: folder.scrubbed.appending(path: Self.fileName), withDestinationURL: target
            )
            #expect(throws: LocalClaudeError.writeFailed(file: Self.fileName, call: "open", errno: ELOOP)) {
                try LocalClaudeScrubPipeline.run(folder: folder, secrets: FakeSecrets.identity)
            }
            #expect(!FileManager.default.fileExists(atPath: target.path(percentEncoded: false)))
        }
    }
#endif
