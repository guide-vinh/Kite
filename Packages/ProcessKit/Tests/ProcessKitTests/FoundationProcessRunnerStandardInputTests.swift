import CoreKit
import Foundation
import ProcessKit
import Testing

/// `standardInput` of `FoundationProcessRunner.run`: exact bytes, large payloads in both directions,
/// children that never read, and the null device for `nil`.
struct FoundationProcessRunnerStandardInputTests {
    private static let largeSize = 2 * 1024 * 1024
    private static let timeout: Duration = .seconds(1)
    /// Generous upper bound for "returned promptly" checks on a loaded machine.
    private static let slack: Duration = .seconds(4)
    private static let shortGrace: Duration = .milliseconds(200)

    /// Deterministic bytes covering every value, including NUL.
    private static func pattern(count: Int) -> Data {
        Data((0 ..< count).map { UInt8(truncatingIfNeeded: $0 &* 31 &+ $0 / 256) })
    }

    private func run(
        _ script: String,
        input: Data?,
        harness: ShellScriptHarness,
        runner: FoundationProcessRunner? = nil,
        timeout: Duration = .seconds(30)
    ) async throws(ProcessError) -> ProcessResult {
        try await (runner ?? harness.runner()).run(
            executable: harness.shell,
            arguments: ["-c", script],
            environment: harness.childEnvironment,
            currentDirectory: nil,
            standardInput: input,
            timeout: timeout
        )
    }

    @Test func catEchoesStdinExactlyIncludingNULBytes() async throws {
        let harness = try #require(ShellScriptHarness())
        let input = Data("a\0b\0 tệp mới\n".utf8) + Self.pattern(count: 512)
        let result = try await run("exec cat", input: input, harness: harness)
        #expect(result.status == .exited(0))
        #expect(result.standardOutput == input)
        #expect(result.standardError.isEmpty)
    }

    @Test func largeStdinAndLargeStdoutDoNotDeadlock() async throws {
        let harness = try #require(ShellScriptHarness())
        let input = Self.pattern(count: Self.largeSize)
        let result = try await run("exec cat", input: input, harness: harness)
        #expect(result.status == .exited(0))
        #expect(result.standardOutput.count == Self.largeSize)
        #expect(result.standardOutput == input)
    }

    @Test func childExitingWithoutReadingLargeStdinReturnsNormally() async throws {
        let harness = try #require(ShellScriptHarness())
        let result = try await run("exit 7", input: Self.pattern(count: Self.largeSize), harness: harness)
        // Reaching this line at all means the app survived the closed pipe (no SIGPIPE).
        #expect(result.status == .exited(7))
        #expect(result.standardOutput.isEmpty)
    }

    @Test func childReadingPartOfLargeStdinReturnsNormally() async throws {
        let harness = try #require(ShellScriptHarness())
        let input = Self.pattern(count: Self.largeSize)
        let result = try await run("exec head -c 10", input: input, harness: harness)
        #expect(result.status == .exited(0))
        #expect(result.standardOutput == input.prefix(10))
    }

    @Test func nilStdinIsTheNullDevice() async throws {
        let harness = try #require(ShellScriptHarness())
        let result = try await run("exec cat", input: nil, harness: harness, timeout: .seconds(5))
        #expect(result.status == .exited(0))
        #expect(result.standardOutput.isEmpty)
    }

    @Test func emptyStdinIsEOF() async throws {
        let harness = try #require(ShellScriptHarness())
        let result = try await run("exec cat", input: Data(), harness: harness, timeout: .seconds(5))
        #expect(result.status == .exited(0))
        #expect(result.standardOutput.isEmpty)
    }

    @Test func childNeverReadingNorExitingTimesOutWithoutHanging() async throws {
        let harness = try #require(ShellScriptHarness())
        let clock = ContinuousClock()
        let start = clock.now
        let error = await #expect(throws: ProcessError.self) {
            try await run(
                "exec sleep 60", input: Self.pattern(count: Self.largeSize), harness: harness,
                runner: harness.runner(gracePeriod: Self.shortGrace), timeout: Self.timeout
            )
        }
        let elapsed = clock.now - start
        #expect(error == .timedOut(executable: harness.shell, timeout: Self.timeout))
        #expect(elapsed >= Self.timeout)
        #expect(elapsed < Self.timeout + Self.slack)
    }
}
