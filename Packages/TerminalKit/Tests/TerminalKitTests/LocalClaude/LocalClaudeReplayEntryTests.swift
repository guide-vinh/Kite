#if KITE_LOCAL_RECORDINGS
    import Foundation
    import Testing

    /// The entry point of `make replay-claude` (brief T16 B4). Compiled only with `-DKITE_LOCAL_RECORDINGS`, run
    /// only by that target (`make test-termrec` skips it). Fails, never skips, when `KITE_CLAUDE_RECORDINGS` is
    /// missing, `scrubbed/` holds no recording, or a file there is not scrubbed. Prints counts per category and the
    /// decision paragraph (sequence kinds) only; the reports with screen text stay in `reports/`.
    @Suite("LocalClaude replay entry (make replay-claude)")
    struct LocalClaudeReplayEntryTests {
        @Test func replayEveryScrubbedRecording() throws {
            let folder = try LocalClaudeFolder.fromEnvironment(ProcessInfo.processInfo.environment)
            let secrets = try LocalClaudeSecrets.collect(folder: folder)
            let summaries = try LocalClaudeReplayPipeline.run(folder: folder, secrets: secrets)
            for line in summaries.flatMap(\.lines) {
                print(line)
            }
            print(
                "LocalClaude replay: done, \(summaries.count) recording(s), reports in \(LocalClaudeFolder.reportsName)/"
            )
        }
    }
#endif
