import AppKit
import CoreKit
import Darwin
import Foundation
@testable import TerminalKit
import Testing

/// `start()` errors and the spawn seams (T10 tests 9 and 10): synchronous validation, an asynchronous spawn failure
/// written into the screen, `terminate()` while the spawn runs, output delivered after the exit.
@MainActor
@Suite(.timeLimit(ObservedChange.hangGuard))
struct KiteSessionStartTests {
    @Test func missingShellThrowsNoUsableShell() throws {
        let directory = try TerminalTestSupport.makeTemporaryDirectory()
        defer { try? FileManager.default.removeItem(at: directory) } // test cleanup; failure is harmless
        let configuration = try TerminalTestSupport.isolatedConfiguration(directory: directory, shell: nil)
        let session = KiteSessionTestSupport.makeSession(configuration)
        #expect(throws: TerminalError.noUsableShell) { try session.start() }
        #expect(session.state == .idle)
        #expect(session.exitStatus == nil)
    }

    @Test func missingDirectoryThrowsWorkingDirectoryMissing() throws {
        let directory = try TerminalTestSupport.makeTemporaryDirectory()
        defer { try? FileManager.default.removeItem(at: directory) } // test cleanup; failure is harmless
        let missing = directory.appending(path: "missing-\(UUID().uuidString)", directoryHint: .isDirectory)
        let configuration = try TerminalTestSupport.isolatedConfiguration(
            directory: missing, shell: TerminalTestSupport.systemShell()
        )
        let session = KiteSessionTestSupport.makeSession(configuration)
        #expect(throws: TerminalError.workingDirectoryMissing(missing)) { try session.start() }
        #expect(session.state == .idle)
    }

    @Test func asyncSpawnFailureIsShownOnTheScreenAndEndsTheSessionOnce() async throws {
        let directory = try TerminalTestSupport.makeTemporaryDirectory()
        defer { try? FileManager.default.removeItem(at: directory) } // test cleanup; failure is harmless
        let failure = PTYError.callFailed(call: "posix_spawn", code: ENOENT)
        var seams = KiteTerminalSeams.machineIndependent
        seams.launcher = { _, _, master throws(PTYError) in
            master.close()
            throw failure
        }
        let session = try KiteSessionTestSupport.shellSession(in: directory, seams: seams)
        let recorder = KiteExitRecorder()
        recorder.attach(to: session)
        let shell = try TerminalTestSupport.systemShell()
        let message = try #require(
            PTYErrorMapping.terminalError(for: failure, shell: shell, workingDirectory: directory).errorDescription
        )

        try session.start()
        #expect(await ObservedChange.wait { session.exitStatus != nil })
        try await Task.sleep(for: TerminalTestSupport.settleInterval)
        #expect(session.exitStatus == .unknown)
        #expect(recorder.statuses == [.unknown])
        #expect(recorder.calledOnMainThread == [true])
        // Rows joined without separators, so a message wrapped at the right margin reads as one string.
        let screen = KiteSessionTestSupport.screenLines(of: session.gridView).joined()
        #expect(screen.contains(message), "\(screen)")
        try session.start() // a second start does nothing
        #expect(recorder.statuses.count == 1)
    }

    @Test func terminateWhileTheSpawnRunsEndsTheShellOnceItStarted() async throws {
        let directory = try TerminalTestSupport.makeTemporaryDirectory()
        defer { try? FileManager.default.removeItem(at: directory) } // test cleanup; failure is harmless
        let gate = KiteSpawnGate()
        var seams = KiteTerminalSeams.machineIndependent
        seams.launcher = gate.launcher
        let session = try KiteSessionTestSupport.shellSession(in: directory, seams: seams)
        let recorder = KiteExitRecorder()
        recorder.attach(to: session)

        try session.start()
        #expect(try await TerminalTestSupport.waitUntil { gate.isWaiting })
        #expect(session.state == .starting)
        #expect(await session.foregroundActivity() == .idle)
        session.terminate()
        gate.open()

        #expect(await ObservedChange.wait { session.exitStatus != nil })
        let pid = try KiteSessionTestSupport.pid(of: session)
        #expect(try await TerminalTestSupport.waitUntil { TerminalTestSupport.processIsGone(pid) })
        try await Task.sleep(for: TerminalTestSupport.settleInterval)
        #expect(recorder.statuses.count == 1)
        #expect(session.state == .exited)
    }

    /// Output may arrive after `onExit` (T2b finding 1): it is still shown, and the session's end does not change.
    @Test func outputAfterExitIsShownWithoutASecondExit() async throws {
        let directory = try TerminalTestSupport.makeTemporaryDirectory()
        defer { try? FileManager.default.removeItem(at: directory) } // test cleanup; failure is harmless
        let session = try KiteSessionTestSupport.shellSession(in: directory)
        let recorder = KiteExitRecorder()
        recorder.attach(to: session)
        try await KiteSessionTestSupport.startAndWait(session)
        KiteSessionTestSupport.type("exit 4", into: session)
        #expect(await ObservedChange.wait { session.exitStatus != nil })

        let late = Array("\r\nlate-output\u{1B}[c".utf8)
        late.withUnsafeBytes { session.pump.deliver($0) } // the reader thread's entry point
        #expect(try await KiteSessionTestSupport.waitForScreen("late-output", in: session))
        try await Task.sleep(for: TerminalTestSupport.settleInterval)
        #expect(session.exitStatus == .exited(4))
        #expect(session.state == .exited)
        #expect(recorder.statuses == [.exited(4)])
    }
}
