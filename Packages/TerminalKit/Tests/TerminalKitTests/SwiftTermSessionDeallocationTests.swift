import CoreKit
import Darwin
import Foundation
@testable import TerminalKit
import Testing

/// A session dropped without `terminate()` must still end and reap its shell (Fix round 1, finding F1).
@MainActor
@Suite(.timeLimit(ObservedChange.hangGuard))
struct SwiftTermSessionDeallocationTests {
    private final class ExitRecorder {
        var statuses: [TerminalExitStatus] = []
    }

    private final class WeakSession {
        weak var session: SwiftTermSession?
    }

    private struct Dropped {
        let reference: WeakSession
        let pid: pid_t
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

    private func runningPID(of session: SwiftTermSession) throws -> pid_t {
        guard case let .running(pid) = session.state else {
            Issue.record("session is not running: \(session.state)")
            throw CancellationError()
        }
        return pid
    }

    /// Starts a session (after `prepare`), keeps only a weak reference and the PID, and drops the session.
    private func startAndDrop(
        in directory: URL,
        prepare: (SwiftTermSession) async throws -> Void = { _ in }
    ) async throws -> Dropped {
        let reference = WeakSession()
        var session: SwiftTermSession? = try startedSession(in: directory)
        let started = try #require(session)
        let pid = try runningPID(of: started)
        #expect(started.pidPendingCleanup == pid)
        try await prepare(started)
        reference.session = started
        session = nil
        _ = session // the last strong reference is gone here
        return Dropped(reference: reference, pid: pid)
    }

    @Test func droppedRunningSessionIsDeallocatedAndItsShellReaped() async throws {
        let directory = try TerminalTestSupport.makeTemporaryDirectory()
        defer { try? FileManager.default.removeItem(at: directory) } // test cleanup; failure is harmless
        let dropped = try await startAndDrop(in: directory)

        #expect(try await TerminalTestSupport.waitUntil { dropped.reference.session == nil })
        #expect(try await TerminalTestSupport.waitUntil { TerminalTestSupport.processIsGone(dropped.pid) })
    }

    /// The shell ignores SIGHUP and SIGTERM, so only the SIGKILL escalation after the grace period can end it.
    @Test func droppedSessionWhoseShellIgnoresSignalsIsKilledAndReaped() async throws {
        let directory = try TerminalTestSupport.makeTemporaryDirectory()
        defer { try? FileManager.default.removeItem(at: directory) } // test cleanup; failure is harmless
        let marker = directory.appending(path: "traps-installed")
        let markerPath = try TerminalTestSupport.physicalPath(of: directory) + "/" + marker.lastPathComponent
        let dropped = try await startAndDrop(in: directory) { session in
            session.terminalView.send(txt: "trap '' HUP TERM; : > '\(markerPath)'\n")
            let trapsInstalled = try await TerminalTestSupport.waitUntil {
                FileManager.default.fileExists(atPath: marker.path(percentEncoded: false))
            }
            #expect(trapsInstalled)
        }

        #expect(try await TerminalTestSupport.waitUntil { dropped.reference.session == nil })
        #expect(try await TerminalTestSupport.waitUntil { TerminalTestSupport.processIsGone(dropped.pid) })
    }

    @Test func naturallyExitedSessionHasNothingToCleanUpWhenDropped() async throws {
        let directory = try TerminalTestSupport.makeTemporaryDirectory()
        defer { try? FileManager.default.removeItem(at: directory) } // test cleanup; failure is harmless
        let recorder = ExitRecorder()
        let dropped = try await startAndDrop(in: directory) { session in
            session.onExit = { recorder.statuses.append($0) }
            session.terminalView.send(txt: "exit 5\n")
            let exited = await ObservedChange.wait { session.exitStatus != nil }
            #expect(exited)
            #expect(session.exitStatus == .exited(5))
            #expect(session.state == .exited)
            #expect(session.pidPendingCleanup == nil) // deinit will not signal anything
        }

        #expect(try await TerminalTestSupport.waitUntil { dropped.reference.session == nil })
        #expect(try await TerminalTestSupport.waitUntil { TerminalTestSupport.processIsGone(dropped.pid) })
        try await Task.sleep(for: TerminalTestSupport.settleInterval)
        #expect(recorder.statuses == [.exited(5)])
    }

    @Test func terminatedSessionHandsItsPIDToTheReaperAndIsDeallocated() async throws {
        let directory = try TerminalTestSupport.makeTemporaryDirectory()
        defer { try? FileManager.default.removeItem(at: directory) } // test cleanup; failure is harmless
        let dropped = try await startAndDrop(in: directory) { session in
            session.terminate()
            #expect(session.pidPendingCleanup == nil) // the reaper owns the PID now; deinit must not signal it
        }

        #expect(try await TerminalTestSupport.waitUntil { TerminalTestSupport.processIsGone(dropped.pid) })
        #expect(try await TerminalTestSupport.waitUntil { dropped.reference.session == nil })
    }
}
