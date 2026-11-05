import CoreKit
import Darwin
@testable import TerminalKit
import Testing

/// TE-PTY-04: the child starts with default signal handlers and an empty signal mask, whatever the spawning process
/// ignores or blocks. The test process ignores SIGUSR2 and blocks SIGUSR1 on the spawning thread only for the moment
/// of the spawn; then it sends each signal to its own child (`sleep`), whose default action is to terminate.
/// An inherited ignore or block would leave `sleep` running until the timeout, failing the test.
struct PTYSpawnSignalTests {
    @Test func signalIgnoredBySpawnerIsDefaultInChild() async throws {
        try await expectChildTerminated(by: SIGUSR2)
    }

    @Test func signalBlockedBySpawnerIsUnblockedInChild() async throws {
        try await expectChildTerminated(by: SIGUSR1)
    }

    private func expectChildTerminated(by signal: Int32) async throws {
        let environment = try await PTYTestEnvironment()
        defer { environment.removeDirectory() }
        let request = try environment.request(environment.executable("sleep"), arguments: ["sleep", "100"])
        let spawned = try Self.spawnIgnoringUSR2AndBlockingUSR1 { try PTYTestChild(request) }
        try await PTYTestChild.run(spawned) { child in
            #expect(kill(child.pid, signal) == 0)
            let status = try await child.waitForExit()
            #expect(WaitStatus.decode(status) == .signaled(signal))
        }
    }

    /// Runs `spawn` synchronously (no suspension, so the thread cannot change) with SIGUSR2 ignored process-wide and
    /// SIGUSR1 blocked on this thread, then restores both.
    private static func spawnIgnoringUSR2AndBlockingUSR1(
        _ spawn: () throws -> PTYTestChild
    ) throws -> PTYTestChild {
        var ignore = sigaction()
        ignore.__sigaction_u.__sa_handler = SIG_IGN
        var previousAction = sigaction()
        try #require(sigaction(SIGUSR2, &ignore, &previousAction) == 0)
        defer { sigaction(SIGUSR2, &previousAction, nil) }

        var blocked = sigset_t()
        sigemptyset(&blocked)
        sigaddset(&blocked, SIGUSR1)
        var previousMask = sigset_t()
        try #require(pthread_sigmask(SIG_BLOCK, &blocked, &previousMask) == 0)
        defer { pthread_sigmask(SIG_SETMASK, &previousMask, nil) }
        return try spawn()
    }
}
