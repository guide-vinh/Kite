import CoreKit
import Foundation
import Testing

/// The `ProcessRunner` default for `outputLimit` (used by runners that cannot stop reading early, such as test fakes):
/// the result is cut to the limit and flagged, exactly like the real runner's.
struct ProcessRunnerOutputLimitDefaultTests {
    private struct FixedOutputRunner: ProcessRunner {
        let output: Data

        func run(
            executable _: URL,
            arguments _: [String],
            environment _: [String: String],
            currentDirectory _: URL?,
            standardInput _: Data?,
            timeout _: Duration
        ) async throws(ProcessError) -> ProcessResult {
            ProcessResult(status: .exited(0), standardOutput: output, standardError: Data("e".utf8))
        }
    }

    private func run(_ runner: FixedOutputRunner, limit: Int?) async throws -> ProcessResult {
        try await runner.run(
            executable: URL(filePath: "tool"), arguments: [], environment: [:], currentDirectory: nil,
            standardInput: nil, timeout: .seconds(1), outputLimit: limit
        )
    }

    @Test func outputOverTheLimitIsCutAndFlagged() async throws {
        let result = try await run(FixedOutputRunner(output: Data("abcdef".utf8)), limit: 4)

        #expect(result == ProcessResult(
            status: .exited(0), standardOutput: Data("abcd".utf8), standardError: Data("e".utf8),
            isOutputTruncated: true
        ))
    }

    @Test(arguments: [6, 100, nil] as [Int?])
    func outputWithinTheLimitOrWithoutOneIsUnchanged(limit: Int?) async throws {
        let result = try await run(FixedOutputRunner(output: Data("abcdef".utf8)), limit: limit)

        #expect(result == ProcessResult(
            status: .exited(0), standardOutput: Data("abcdef".utf8), standardError: Data("e".utf8)
        ))
    }
}
