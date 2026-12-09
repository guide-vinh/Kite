import CoreKit
import Darwin
@testable import TerminalKit
import Testing

/// FIXBASICS: a job the shell runs besides its prompt (`sleep 100 &`, `sleep 100 & wait`) leaves the shell's own group
/// in the foreground, so `foregroundActivity` reads idle; `shellJobs(shellPID:)` names it, so closing asks first.
struct PseudoTerminalShellJobsTests {
    @Test func theIdleShellHasNoJobs() async throws {
        try await withShell { terminal, _, inspector in
            #expect(await inspector.shellJobs(shellPID: terminal.pid) == .idle)
        }
    }

    @Test func aBackgroundJobAtThePromptIsAJob() async throws {
        try await withShell { terminal, recorder, inspector in
            let offset = recorder.output.count
            try terminal.write(Array(("sleep 100 &" + PTYTestBytes.returnKey).utf8))
            let prompted = try await recorder.waitForOutput(PTYTestEnvironment.prompt, after: offset)
            try #require(prompted, "output: \(recorder.output)")
            #expect(await terminal.foregroundActivity(using: inspector) == .idle)
            #expect(try await waitForJobs(["sleep"], of: terminal, inspector: inspector))
        }
    }

    @Test func aJobTheShellWaitsForIsAJob() async throws {
        try await withShell { terminal, _, inspector in
            try terminal.write(Array(("sleep 100 & wait" + PTYTestBytes.returnKey).utf8))
            #expect(try await waitForJobs(["sleep"], of: terminal, inspector: inspector))
            #expect(await terminal.foregroundActivity(using: inspector) == .idle)
        }
    }

    /// Starts an interactive shell, waits for its prompt, runs `body` and ends the shell.
    private func withShell(
        _ body: (PseudoTerminal, PseudoTerminalRecorder, LibprocForegroundProcessInspector) async throws -> Void
    ) async throws {
        let environment = try await PTYTestEnvironment()
        defer { environment.removeDirectory() }
        let recorder = PseudoTerminalRecorder()
        let terminal = try await recorder.start(environment.interactiveShell())
        defer { terminal.terminate() }
        let prompted = try await recorder.waitForOutput(PTYTestEnvironment.prompt)
        try #require(prompted, "output: \(recorder.output)")
        try await body(terminal, recorder, LibprocForegroundProcessInspector())
    }

    /// Polls `shellJobs` until it names `names` or the process timeout passes.
    private func waitForJobs(
        _ names: [String], of terminal: PseudoTerminal, inspector: LibprocForegroundProcessInspector
    ) async throws -> Bool {
        let clock = ContinuousClock()
        let deadline = clock.now + PTYTestTiming.processTimeout
        while clock.now < deadline {
            if await inspector.shellJobs(shellPID: terminal.pid) == .running(processNames: names) {
                return true
            }
            try await Task.sleep(for: PTYTestTiming.pollInterval)
        }
        return false
    }
}
