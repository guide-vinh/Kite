#if KITE_LOCAL_RECORDINGS
    import Foundation
    import Testing

    /// The entry point of `make scrub-claude` (brief T16 B4). Compiled only with `-DKITE_LOCAL_RECORDINGS`, run only by
    /// that target (`make test-termrec` skips it). Fails, never skips, when `KITE_CLAUDE_RECORDINGS` is missing or
    /// `raw/` holds no recording. Prints file names and counts only.
    @Suite("LocalClaude scrub entry (make scrub-claude)")
    struct LocalClaudeScrubEntryTests {
        @Test func scrubEveryRawRecording() throws {
            let folder = try LocalClaudeFolder.fromEnvironment(ProcessInfo.processInfo.environment)
            let secrets = try LocalClaudeSecrets.collect(folder: folder)
            let summaries = try LocalClaudeScrubPipeline.run(folder: folder, secrets: secrets)
            for summary in summaries {
                print(summary.line)
            }
            print(
                "LocalClaude scrub: done, \(summaries.count) recording(s) written to \(LocalClaudeFolder.scrubbedName)/"
            )
        }
    }
#endif
