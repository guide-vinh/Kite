import AppKit
import CoreKit
import Foundation
@testable import TerminalKit
import Testing

/// `foregroundActivity()` for the close-confirm and the rail (T10 test 6, TE-PTY-11, hosted): idle before the spawn,
/// idle at the prompt, running with `sleep`, idle after the exit.
@MainActor
@Suite(.timeLimit(ObservedChange.hangGuard))
struct KiteSessionForegroundTests {
    /// Ctrl-C: the line discipline sends SIGINT to the foreground group.
    private static let interrupt: [UInt8] = [0x03]

    @Test func activityFollowsTheForegroundProcess() async throws {
        let directory = try TerminalTestSupport.makeTemporaryDirectory()
        defer { try? FileManager.default.removeItem(at: directory) } // test cleanup; failure is harmless
        let session = try KiteSessionTestSupport.shellSession(in: directory)
        defer { session.terminate() }
        #expect(await session.foregroundActivity() == .idle) // not started

        try await KiteSessionTestSupport.startAndWait(session)
        KiteSessionTestSupport.type("true", into: session)
        try await Task.sleep(for: TerminalTestSupport.settleInterval)
        #expect(await session.foregroundActivity() == .idle)

        KiteSessionTestSupport.type("sleep \(TerminalTestSupport.runningCommandSeconds)", into: session)
        #expect(try await KiteSessionTestSupport.waitForSleep(in: session))
        let activity = await session.foregroundActivity()
        #expect(activity == .running(processNames: ["sleep"]))

        session.gridView.send(Self.interrupt)
        #expect(try await KiteSessionTestSupport.waitForActivity(of: session) { $0 == .idle })
    }

    @Test func exitedSessionIsIdle() async throws {
        let directory = try TerminalTestSupport.makeTemporaryDirectory()
        defer { try? FileManager.default.removeItem(at: directory) } // test cleanup; failure is harmless
        let session = try KiteSessionTestSupport.shellSession(in: directory)
        try await KiteSessionTestSupport.startAndWait(session)
        KiteSessionTestSupport.type("exit 0", into: session)
        #expect(await ObservedChange.wait { session.exitStatus != nil })
        #expect(await session.foregroundActivity() == .idle)
    }
}
