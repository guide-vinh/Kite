import CoreKit
import Darwin
@testable import TerminalKit
import Testing

/// TE-PTY-03 with job control: an interactive shell puts `sleep` in its own foreground group, Ctrl-C ends only that
/// job, and the shell takes the terminal back.
///
/// Markers use `$((6*7))` so the echoed command line (`…$((6*7))`) never matches the command's output (`…42`).
struct PTYJobControlTests {
    @Test func controlCEndsForegroundJobAndShellSurvives() async throws {
        let environment = try await PTYTestEnvironment()
        defer { environment.removeDirectory() }
        try await PTYTestChild.run(environment.interactiveShell()) { shell in
            let prompted = try await shell.waitForPrompt(number: 1)
            try #require(prompted, "output: \(shell.output)")
            #expect(shell.foregroundGroup == shell.pid)

            shell.type("sleep 100" + PTYTestBytes.returnKey)
            let jobGroup = try await waitForSleepJob(in: shell)
            try #require(jobGroup != nil, "output: \(shell.output)")
            #expect(jobGroup != shell.pid)

            shell.write([PTYTestBytes.controlC])
            let shellIsBack = try await shell.waitUntil { shell.foregroundGroup == shell.pid }
            #expect(shellIsBack)
            // The job's group leader is the `sleep` itself; `kill(_, 0)` only checks that it exists.
            let sleepPID = try #require(jobGroup)
            let sleepGone = try await shell.waitUntil { kill(sleepPID, 0) == -1 && errno == ESRCH }
            #expect(sleepGone)

            let offset = shell.output.count
            shell.type("echo ALIVE_$((6*7))" + PTYTestBytes.returnKey)
            let alive = try await shell.waitForOutput("ALIVE_42", after: offset)
            #expect(alive, "output: \(shell.output)")
            #expect(shell.rawExitStatus == nil)
        }
    }

    /// Waits until the foreground group is not the shell's and the inspector names it `sleep`; returns that group.
    private func waitForSleepJob(in shell: PTYTestChild) async throws -> pid_t? {
        let inspector = LibprocForegroundProcessInspector()
        let clock = ContinuousClock()
        let deadline = clock.now + PTYTestTiming.processTimeout
        while clock.now < deadline {
            let group = shell.foregroundGroup
            if group > 0, group != shell.pid {
                let activity = await inspector.activity(shellPID: shell.pid, terminalDescriptor: dup(shell.master))
                if activity == .running(processNames: ["sleep"]) {
                    return group
                }
            }
            try await Task.sleep(for: PTYTestTiming.pollInterval)
        }
        return nil
    }
}
