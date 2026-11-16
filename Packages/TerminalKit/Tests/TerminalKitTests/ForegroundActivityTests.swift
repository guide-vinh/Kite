import CoreKit
import Darwin
import Foundation
@testable import TerminalKit
import Testing

/// Foreground process detection on a real pty: `sh` from the system default PATH in an isolated temp HOME.
@MainActor
@Suite(.timeLimit(ObservedChange.hangGuard))
struct ForegroundActivityTests {
    private enum Constants {
        /// Still runs while the test looks at it, under any load (`runningCommandSeconds`); the test ends it.
        static let sleepSeconds = TerminalTestSupport.runningCommandSeconds
        /// Ctrl-C: the shell's line discipline sends SIGINT to the foreground group.
        static let interrupt = "\u{3}"
    }

    private func startedSession(in directory: URL) throws -> SwiftTermSession {
        let configuration = try TerminalTestSupport.isolatedConfiguration(
            directory: directory,
            shell: TerminalTestSupport.systemShell()
        )
        let session = TerminalTestSupport.makeSession(configuration)
        try session.start()
        return session
    }

    /// Polls `foregroundActivity()` until it equals `expected`, at most `TerminalTestSupport.pollLimit` looks (a
    /// budget of the waiter's own turns on the main actor, as in `TerminalTestSupport.waitUntil`).
    private func waitForActivity(
        _ expected: TerminalForegroundActivity,
        of session: SwiftTermSession
    ) async throws -> Bool {
        for _ in 0 ..< TerminalTestSupport.pollLimit {
            if await session.foregroundActivity() == expected {
                return true
            }
            try await Task.sleep(for: TerminalTestSupport.pollInterval)
        }
        return await session.foregroundActivity() == expected
    }

    @Test func idleShellIsIdle() async throws {
        let directory = try TerminalTestSupport.makeTemporaryDirectory()
        defer { try? FileManager.default.removeItem(at: directory) } // test cleanup; failure is harmless
        let session = try startedSession(in: directory)
        defer { session.terminate() }
        session.terminalView.send(txt: "true\n")
        try await Task.sleep(for: TerminalTestSupport.settleInterval)
        #expect(await session.foregroundActivity() == .idle)
    }

    @Test func foregroundCommandIsRunningThenIdleAfterInterrupt() async throws {
        let directory = try TerminalTestSupport.makeTemporaryDirectory()
        defer { try? FileManager.default.removeItem(at: directory) } // test cleanup; failure is harmless
        let session = try startedSession(in: directory)
        defer { session.terminate() }
        session.terminalView.send(txt: "sleep \(Constants.sleepSeconds)\n")

        #expect(try await waitForActivity(.running(processNames: ["sleep"]), of: session))
        session.terminalView.send(txt: Constants.interrupt)
        #expect(try await waitForActivity(.idle, of: session))
    }

    @Test func exitedShellIsIdle() async throws {
        let directory = try TerminalTestSupport.makeTemporaryDirectory()
        defer { try? FileManager.default.removeItem(at: directory) } // test cleanup; failure is harmless
        let session = try startedSession(in: directory)
        session.terminalView.send(txt: "exit 0\n")
        #expect(await ObservedChange.wait { session.exitStatus != nil })
        #expect(await session.foregroundActivity() == .idle)
    }

    @Test func terminatedSessionIsIdleEvenWithACommandRunning() async throws {
        let directory = try TerminalTestSupport.makeTemporaryDirectory()
        defer { try? FileManager.default.removeItem(at: directory) } // test cleanup; failure is harmless
        let session = try startedSession(in: directory)
        session.terminalView.send(txt: "sleep \(Constants.sleepSeconds)\n")
        #expect(try await waitForActivity(.running(processNames: ["sleep"]), of: session))
        session.terminate()
        #expect(await session.foregroundActivity() == .idle)
        #expect(await ObservedChange.wait { session.exitStatus != nil })
        #expect(await session.foregroundActivity() == .idle)
    }

    @Test func neverStartedSessionIsIdle() async throws {
        let directory = try TerminalTestSupport.makeTemporaryDirectory()
        defer { try? FileManager.default.removeItem(at: directory) } // test cleanup; failure is harmless
        let configuration = try TerminalTestSupport.isolatedConfiguration(
            directory: directory,
            shell: TerminalTestSupport.systemShell()
        )
        let session = TerminalTestSupport.makeSession(configuration)
        #expect(await session.foregroundActivity() == .idle)
    }
}
