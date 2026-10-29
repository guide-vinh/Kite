import CoreKit
import Darwin
import Foundation
@testable import TerminalKit
import Testing

/// Integration tests that spawn a real `sh` from the system default PATH in an isolated temp HOME.
@MainActor
struct SwiftTermSessionProcessTests {
    private final class ExitRecorder {
        var statuses: [TerminalExitStatus] = []
    }

    private func startedSession(in directory: URL) throws -> (SwiftTermSession, ExitRecorder) {
        let configuration = try TerminalTestSupport.isolatedConfiguration(
            directory: directory,
            shell: TerminalTestSupport.systemShell()
        )
        let session = TerminalTestSupport.makeSession(configuration)
        let recorder = ExitRecorder()
        session.onExit = { recorder.statuses.append($0) }
        try session.start()
        return (session, recorder)
    }

    private func pid(of session: SwiftTermSession) throws -> pid_t {
        guard case let .running(pid) = session.state else {
            Issue.record("session is not running: \(session.state)")
            throw CancellationError()
        }
        return pid
    }

    @Test func exitCodeIsDecodedAndOnExitFiresOnce() async throws {
        let directory = try TerminalTestSupport.makeTemporaryDirectory()
        defer { try? FileManager.default.removeItem(at: directory) } // test cleanup; failure is harmless
        let (session, recorder) = try startedSession(in: directory)
        let pid = try pid(of: session)
        session.terminalView.send(txt: "exit 7\n")

        #expect(try await TerminalTestSupport.waitUntil { session.exitStatus != nil })
        #expect(session.exitStatus == .exited(7))
        session.terminate() // after a natural exit: must be a no-op
        try await Task.sleep(for: TerminalTestSupport.settleInterval)
        #expect(recorder.statuses == [.exited(7)])
        #expect(try await TerminalTestSupport.waitUntil { TerminalTestSupport.processIsGone(pid) })
    }

    @Test func workingDirectoryAndEnvironmentReachTheShell() async throws {
        let directory = try TerminalTestSupport.makeTemporaryDirectory()
        defer { try? FileManager.default.removeItem(at: directory) } // test cleanup; failure is harmless
        let physical = try TerminalTestSupport.physicalPath(of: directory)
        let (session, recorder) = try startedSession(in: directory)
        let check = #"[ "$(pwd -P)" = '\#(physical)' ] && [ "$TERM" = xterm-256color ]"#
            + #" && [ "$COLORTERM" = truecolor ] && exit 3 || exit 4"#
        session.terminalView.send(txt: check + "\n")

        #expect(try await TerminalTestSupport.waitUntil { session.exitStatus != nil })
        #expect(session.exitStatus == .exited(3))
        #expect(recorder.statuses == [.exited(3)])
    }

    @Test func terminateEndsReapsAndNotifiesOnce() async throws {
        let directory = try TerminalTestSupport.makeTemporaryDirectory()
        defer { try? FileManager.default.removeItem(at: directory) } // test cleanup; failure is harmless
        let (session, recorder) = try startedSession(in: directory)
        let pid = try pid(of: session)
        #expect(kill(pid, 0) == 0)

        session.terminate()
        session.terminate()
        #expect(try await TerminalTestSupport.waitUntil { session.exitStatus != nil })
        #expect(try await TerminalTestSupport.waitUntil { TerminalTestSupport.processIsGone(pid) })
        session.terminate()
        try await Task.sleep(for: TerminalTestSupport.settleInterval)
        #expect(recorder.statuses.count == 1)
        #expect(recorder.statuses.first == session.exitStatus)
        if case .signaled = session.exitStatus {} else {
            Issue.record("expected a signal exit after terminate(), got \(String(describing: session.exitStatus))")
        }
    }

    @Test func terminateBeforeStartIsNoOp() async throws {
        let directory = try TerminalTestSupport.makeTemporaryDirectory()
        defer { try? FileManager.default.removeItem(at: directory) } // test cleanup; failure is harmless
        let configuration = try TerminalTestSupport.isolatedConfiguration(
            directory: directory,
            shell: TerminalTestSupport.systemShell()
        )
        let session = TerminalTestSupport.makeSession(configuration)
        let recorder = ExitRecorder()
        session.onExit = { recorder.statuses.append($0) }
        session.terminate()
        try await Task.sleep(for: TerminalTestSupport.settleInterval)
        #expect(session.exitStatus == nil)
        #expect(session.state == .idle)
        #expect(recorder.statuses.isEmpty)
    }

    @Test func secondStartDoesNotSpawnAnotherProcess() async throws {
        let directory = try TerminalTestSupport.makeTemporaryDirectory()
        defer { try? FileManager.default.removeItem(at: directory) } // test cleanup; failure is harmless
        let (session, recorder) = try startedSession(in: directory)
        let firstPid = try pid(of: session)
        try session.start()
        #expect(session.state == .running(pid: firstPid))
        #expect(session.terminalView.process?.shellPid == firstPid)
        session.terminate()
        #expect(try await TerminalTestSupport.waitUntil { session.exitStatus != nil })
        #expect(recorder.statuses.count == 1)
    }
}
