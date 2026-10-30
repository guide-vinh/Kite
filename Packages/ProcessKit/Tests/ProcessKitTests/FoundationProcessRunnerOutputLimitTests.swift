import CoreKit
import Foundation
import ProcessKit
import Testing

/// `outputLimit`: stdout is never held beyond the limit; the endless writer is stopped and the result is flagged.
/// No elapsed-time assertion: the runs end on the limit, not on a clock. `.timeLimit` is a hang guard only.
@Suite(.timeLimit(.minutes(1)))
struct FoundationProcessRunnerOutputLimitTests {
    /// Far below the 64 KiB read chunk and the pipe buffer, so the limit lands inside one read.
    private static let smallLimit = 10000
    /// Several read chunks, so the limit is reached across reads.
    private static let largeLimit = 5 * ProcessKitLimits.outputReadChunkBytes + 123

    private func run(
        _ script: String,
        limit: Int?,
        harness: ShellScriptHarness
    ) async throws(ProcessError) -> ProcessResult {
        try await harness.runner().run(
            executable: harness.shell, arguments: ["-c", script], environment: harness.childEnvironment,
            currentDirectory: nil, standardInput: nil, timeout: .seconds(60), outputLimit: limit
        )
    }

    @Test(arguments: [smallLimit, largeLimit])
    func endlessOutputIsCutAtTheLimitAndTheProcessEnds(limit: Int) async throws {
        let harness = try #require(ShellScriptHarness())

        let result = try await run("exec yes", limit: limit, harness: harness)

        #expect(result.isOutputTruncated)
        #expect(result.standardOutput.count == limit)
        #expect(result.standardOutput.allSatisfy { $0 == UInt8(ascii: "y") || $0 == UInt8(ascii: "\n") })
        // `yes` never exits by itself: it was stopped (SIGTERM, or SIGPIPE after the read end closed).
        guard case .signaled = result.status else {
            Issue.record("expected a signal, got \(result.status)")
            return
        }
    }

    @Test func outputBelowTheLimitIsCompleteAndNotFlagged() async throws {
        let harness = try #require(ShellScriptHarness())

        let result = try await run("printf 'abc'; printf 'err' >&2", limit: Self.smallLimit, harness: harness)

        #expect(result == ProcessResult(
            status: .exited(0),
            standardOutput: Data("abc".utf8),
            standardError: Data("err".utf8)
        ))
    }

    @Test func noLimitReadsEverything() async throws {
        let harness = try #require(ShellScriptHarness())

        let result = try await run("yes | head -c 300000", limit: nil, harness: harness)

        #expect(result.standardOutput.count == 300_000)
        #expect(!result.isOutputTruncated)
        #expect(result.succeeded)
    }
}
