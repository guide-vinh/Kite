import CoreKit
import Darwin
@testable import TerminalKit
import Testing

/// TE-PTY-03: the PTY slave is the spawned child's controlling terminal.
struct PTYControllingTerminalTests {
    /// Opening `/dev/tty` succeeds only for a process that has a controlling terminal, and the master reports the
    /// child (a session and group leader) as the foreground process group.
    @Test func childOpensDevTTYAndIsForegroundGroup() async throws {
        let environment = try await PTYTestEnvironment()
        defer { environment.removeDirectory() }
        let script = "exec 3</dev/tty && echo CTTY_$((6*7)) && exec sleep 100"
        try await PTYTestChild.run(environment.shellCommand(script)) { child in
            let sawMarker = try await child.waitForOutput("CTTY_42")
            #expect(sawMarker, "output: \(child.output)")
            #expect(child.foregroundGroup == child.pid)
            #expect(getpgid(child.pid) == child.pid)
            #expect(getsid(child.pid) == child.pid)
        }
    }

    /// Without job control (`sleep` is the session leader itself), 0x03 on the master kills it with SIGINT.
    @Test func controlCKillsSessionLeaderWithSIGINT() async throws {
        let environment = try await PTYTestEnvironment()
        defer { environment.removeDirectory() }
        let sleep = try environment.executable("sleep")
        try await PTYTestChild.run(environment.request(sleep, arguments: ["sleep", "100"])) { child in
            let isForeground = try await child.waitUntil { child.foregroundGroup == child.pid }
            #expect(isForeground, "tcgetpgrp(master) = \(child.foregroundGroup), child = \(child.pid)")
            child.write([PTYTestBytes.controlC])
            let status = try await child.waitForExit()
            #expect(WaitStatus.decode(status) == .signaled(SIGINT))
        }
    }
}
