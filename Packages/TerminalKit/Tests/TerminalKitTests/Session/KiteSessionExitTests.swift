import AppKit
import CoreKit
import Darwin
import Foundation
@testable import TerminalKit
import Testing

/// The end of a session (T10 tests 3, 7, 8; ADR 0018): `onExit` exactly once on the main actor for a natural exit
/// and for `terminate()`, the shell reaped; a released session ends its shell without calling `onExit`.
@MainActor
@Suite(.timeLimit(ObservedChange.hangGuard))
struct KiteSessionExitTests {
    private static let exitCode: Int32 = 3
    private static let sleepCommand = "sleep \(TerminalTestSupport.runningCommandSeconds)"

    private final class WeakSession {
        weak var session: KiteTerminalSession?
    }

    @Test func naturalExitReportsTheStatusOnceOnTheMainActor() async throws {
        let directory = try TerminalTestSupport.makeTemporaryDirectory()
        defer { try? FileManager.default.removeItem(at: directory) } // test cleanup; failure is harmless
        let session = try KiteSessionTestSupport.shellSession(in: directory)
        let recorder = KiteExitRecorder()
        recorder.attach(to: session)
        try await KiteSessionTestSupport.startAndWait(session)
        let pid = try KiteSessionTestSupport.pid(of: session)

        KiteSessionTestSupport.type("exit \(Self.exitCode)", into: session)
        #expect(await ObservedChange.wait { session.exitStatus != nil })
        try await Task.sleep(for: TerminalTestSupport.settleInterval)

        #expect(session.exitStatus == .exited(Self.exitCode))
        #expect(recorder.statuses == [.exited(Self.exitCode)])
        #expect(recorder.calledOnMainThread == [true])
        #expect(try await TerminalTestSupport.waitUntil { TerminalTestSupport.processIsGone(pid) })
        session.terminate() // after the end: nothing happens
        try await Task.sleep(for: TerminalTestSupport.settleInterval)
        #expect(recorder.statuses.count == 1)
    }

    @Test func terminateEndsARunningCommandOnceAndReapsTheShell() async throws {
        let directory = try TerminalTestSupport.makeTemporaryDirectory()
        defer { try? FileManager.default.removeItem(at: directory) } // test cleanup; failure is harmless
        let session = try KiteSessionTestSupport.shellSession(in: directory)
        let recorder = KiteExitRecorder()
        recorder.attach(to: session)
        try await KiteSessionTestSupport.startAndWait(session)
        let pid = try KiteSessionTestSupport.pid(of: session)
        KiteSessionTestSupport.type(Self.sleepCommand, into: session)
        #expect(try await KiteSessionTestSupport.waitForSleep(in: session))

        session.terminate()
        session.terminate() // a second call does nothing
        #expect(await ObservedChange.wait { session.exitStatus != nil })
        #expect(try await TerminalTestSupport.waitUntil { TerminalTestSupport.processIsGone(pid) })
        try await Task.sleep(for: TerminalTestSupport.settleInterval)
        #expect(recorder.statuses.count == 1)
        #expect(recorder.calledOnMainThread == [true])
    }

    /// Starts a session running `sleep`, keeps only a weak reference and the shell's PID, and drops the session.
    private func startAndDrop(in directory: URL, recorder: KiteExitRecorder) async throws -> (WeakSession, pid_t) {
        let reference = WeakSession()
        var session: KiteTerminalSession? = try KiteSessionTestSupport.shellSession(in: directory)
        let started = try #require(session)
        recorder.attach(to: started)
        try await KiteSessionTestSupport.startAndWait(started)
        let pid = try KiteSessionTestSupport.pid(of: started)
        KiteSessionTestSupport.type(Self.sleepCommand, into: started)
        #expect(try await KiteSessionTestSupport.waitForSleep(in: started))
        reference.session = started
        session = nil
        _ = session // the last strong reference is gone when this function returns
        return (reference, pid)
    }

    @Test func releasedRunningSessionEndsItsShellWithoutCallingOnExit() async throws {
        let directory = try TerminalTestSupport.makeTemporaryDirectory()
        defer { try? FileManager.default.removeItem(at: directory) } // test cleanup; failure is harmless
        let recorder = KiteExitRecorder()
        let (reference, pid) = try await startAndDrop(in: directory, recorder: recorder)

        #expect(try await TerminalTestSupport.waitUntil { reference.session == nil })
        #expect(try await TerminalTestSupport.waitUntil { TerminalTestSupport.processIsGone(pid) })
        try await Task.sleep(for: TerminalTestSupport.settleInterval)
        #expect(recorder.statuses.isEmpty)
    }
}
