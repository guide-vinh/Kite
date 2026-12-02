import CoreKit
import Darwin
@testable import TerminalKit
import Testing

/// TE-PTY-11 (foreground activity through the real inspector) and TE-PTY-06 (resize reaches the running shell).
///
/// Markers use `$((6*7))` so the echoed command line never matches the command's output.
struct PseudoTerminalForegroundTests {
    private static let resized = PTYWindowSize(rows: 40, columns: 120)

    @Test func foregroundActivityIdleThenRunningThenIdle() async throws {
        let environment = try await PTYTestEnvironment()
        defer { environment.removeDirectory() }
        let recorder = PseudoTerminalRecorder()
        let inspector = LibprocForegroundProcessInspector()
        let terminal = try await recorder.start(environment.interactiveShell())
        defer { terminal.terminate() }
        let prompted = try await recorder.waitForOutput(PTYTestEnvironment.prompt)
        try #require(prompted, "output: \(recorder.output)")
        #expect(await terminal.foregroundActivity(using: inspector) == .idle)

        try terminal.write(Array(("sleep 100" + PTYTestBytes.returnKey).utf8))
        let running = try await waitForActivity(.running(processNames: ["sleep"]), of: terminal, inspector: inspector)
        #expect(running)

        try terminal.write([PTYTestBytes.controlC])
        let idleAgain = try await waitForActivity(.idle, of: terminal, inspector: inspector)
        #expect(idleAgain)

        try terminal.write(Array(("exit" + PTYTestBytes.returnKey).utf8))
        let exited = try await recorder.waitForExit()
        #expect(exited)
        #expect(await terminal.foregroundActivity(using: inspector) == .idle)
        let reaped = try await recorder.waitUntil { PseudoTerminalRecorder.isReaped(terminal.pid) }
        #expect(reaped)
    }

    /// CODEXNL: the synchronous read Shift-Return uses sees no agent at the shell prompt, none while another program
    /// runs, and none once the session ended (the agent rule itself: `TerminalForegroundActivityAgentTests`).
    @Test func foregroundAgentIsNilForTheShellAndOtherPrograms() async throws {
        let environment = try await PTYTestEnvironment()
        defer { environment.removeDirectory() }
        let recorder = PseudoTerminalRecorder()
        let inspector = LibprocForegroundProcessInspector()
        let terminal = try await recorder.start(environment.interactiveShell())
        let prompted = try await recorder.waitForOutput(PTYTestEnvironment.prompt)
        try #require(prompted, "output: \(recorder.output)")
        #expect(terminal.foregroundAgent == nil)
        try terminal.write(Array(("sleep 100" + PTYTestBytes.returnKey).utf8))
        let running = try await waitForActivity(.running(processNames: ["sleep"]), of: terminal, inspector: inspector)
        try #require(running)
        #expect(terminal.foregroundOwner == .program)
        #expect(terminal.foregroundAgent == nil)
        terminal.terminate()
        #expect(terminal.foregroundAgent == nil)
    }

    @Test func resizeReachesTheChild() async throws {
        let environment = try await PTYTestEnvironment()
        defer { environment.removeDirectory() }
        let recorder = PseudoTerminalRecorder()
        try await recorder.run(environment.interactiveShell()) { terminal in
            let prompted = try await recorder.waitForOutput(PTYTestEnvironment.prompt)
            try #require(prompted, "output: \(recorder.output)")
            try terminal.resize(Self.resized)
            let offset = recorder.output.count
            try terminal.write(Array(("stty size; echo SIZE_$((6*7))" + PTYTestBytes.returnKey).utf8))
            let done = try await recorder.waitForOutput("SIZE_42", after: offset)
            try #require(done, "output: \(recorder.output)")
            #expect(recorder.output.dropFirst(offset).contains("40 120"), "output: \(recorder.output)")
        }
    }

    /// Polls `foregroundActivity` until it equals `expected` or the process timeout passes.
    private func waitForActivity(
        _ expected: TerminalForegroundActivity,
        of terminal: PseudoTerminal,
        inspector: LibprocForegroundProcessInspector
    ) async throws -> Bool {
        let clock = ContinuousClock()
        let deadline = clock.now + PTYTestTiming.processTimeout
        while clock.now < deadline {
            if await terminal.foregroundActivity(using: inspector) == expected {
                return true
            }
            try await Task.sleep(for: PTYTestTiming.pollInterval)
        }
        return false
    }
}
