import CoreKit
import Foundation
import ProcessKit
import Testing

struct FoundationProcessRunnerTests {
    private static let largeOutputSize = 2 * 1024 * 1024

    @Test func propagatesExitCode() async throws {
        let harness = try #require(ShellScriptHarness())
        let result = try await harness.run("exit 3")
        #expect(result.status == .exited(3))
        #expect(!result.succeeded)
    }

    @Test func reportsUncaughtSignal() async throws {
        let harness = try #require(ShellScriptHarness())
        let result = try await harness.run("kill -TERM $$")
        #expect(result.status == .signaled(SIGTERM))
    }

    @Test func capturesStdoutAndStderrSeparately() async throws {
        let harness = try #require(ShellScriptHarness())
        let result = try await harness.run("printf 'to-out'; printf 'to-err' >&2")
        #expect(result.succeeded)
        #expect(String(decoding: result.standardOutput, as: UTF8.self) == "to-out")
        #expect(String(decoding: result.standardError, as: UTF8.self) == "to-err")
    }

    @Test func largeOutputOnBothStreamsDoesNotDeadlock() async throws {
        let harness = try #require(ShellScriptHarness())
        let script = "(yes | head -c \"$1\") & (yes | head -c \"$1\" >&2) & wait"
        let result = try await harness.run(script, argument: String(Self.largeOutputSize))
        #expect(result.succeeded)
        #expect(result.standardOutput.count == Self.largeOutputSize)
        #expect(result.standardError.count == Self.largeOutputSize)
    }

    @Test func honoursCurrentDirectory() async throws {
        let harness = try #require(ShellScriptHarness())
        let directory = try TemporaryDirectory()
        defer { directory.remove() }
        let result = try await harness.run("pwd -P", currentDirectory: directory.url)
        let printed = String(decoding: result.standardOutput, as: UTF8.self)
            .trimmingCharacters(in: .newlines)
        // `pwd -P` prints the physical path (e.g. with `/private`); URL's resolver normalizes that prefix away,
        // so resolve both sides the same way before comparing.
        #expect(printed.hasPrefix("/"))
        #expect(
            URL(fileURLWithPath: printed).resolvingSymlinksInPath().path
                == directory.url.resolvingSymlinksInPath().path
        )
    }

    @Test func nonexistentExecutableThrowsLaunchFailed() async throws {
        let harness = try #require(ShellScriptHarness())
        let directory = try TemporaryDirectory()
        defer { directory.remove() }
        let missing = directory.url.appendingPathComponent("does-not-exist")
        let error = await #expect(throws: ProcessError.self) {
            try await harness.runner().run(
                executable: missing, arguments: [], environment: [:], currentDirectory: nil, timeout: .seconds(5)
            )
        }
        guard case let .launchFailed(executable, reason) = error else {
            Issue.record("Expected .launchFailed, got \(String(describing: error))")
            return
        }
        #expect(executable == missing)
        #expect(!reason.isEmpty)
    }

    @Test func passesEnvironmentExactly() async throws {
        let harness = try #require(ShellScriptHarness())
        #expect(ProcessInfo.processInfo.environment["HOME"] != nil)
        var environment = harness.childEnvironment
        environment["KITE_TEST_VARIABLE"] = "value with spaces = ✓"
        let script = "printf '%s|' \"$KITE_TEST_VARIABLE\"; if [ -z \"${HOME+x}\" ]; then printf unset; else printf set; fi"
        let result = try await harness.run(script, environment: environment)
        #expect(String(decoding: result.standardOutput, as: UTF8.self) == "value with spaces = ✓|unset")
    }
}
