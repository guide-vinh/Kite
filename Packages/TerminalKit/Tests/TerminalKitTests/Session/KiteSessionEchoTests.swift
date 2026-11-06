import AppKit
import CoreKit
import Foundation
@testable import TerminalKit
import Testing

/// Input reaches the shell through the view and output reaches the screen; the emulator's replies reach the program
/// (T10 tests 1 and 11, hosted on the system `sh`).
@MainActor
@Suite(.timeLimit(ObservedChange.hangGuard))
struct KiteSessionEchoTests {
    @Test func typedCommandOutputAppearsOnTheScreen() async throws {
        let directory = try TerminalTestSupport.makeTemporaryDirectory()
        defer { try? FileManager.default.removeItem(at: directory) } // test cleanup; failure is harmless
        let session = try KiteSessionTestSupport.shellSession(in: directory)
        defer { session.terminate() }
        session.gridView.setFrameSize(KiteSessionTestSupport.viewSize)
        try await KiteSessionTestSupport.startAndWait(session)

        let id = UUID().uuidString
        // The typed line shows the quotes; only the command's output has the marker without them.
        KiteSessionTestSupport.type("echo kite-t10-\"\(id)\"", into: session)
        let shown = try await KiteSessionTestSupport.waitForScreen("kite-t10-\(id)", in: session)
        #expect(shown, "\(KiteSessionTestSupport.screenText(of: session))")
    }

    /// The program asks for the primary device attributes (`CSI c`) and reads the answer from its input: the bytes it
    /// reads are exactly what the emulator replies.
    @Test func deviceAttributesReplyReachesTheProgram() async throws {
        let expected = Self.deviceAttributesReply()
        try #require(!expected.isEmpty)
        let directory = try TerminalTestSupport.makeTemporaryDirectory()
        defer { try? FileManager.default.removeItem(at: directory) } // test cleanup; failure is harmless
        let session = try KiteSessionTestSupport.shellSession(in: directory)
        defer { session.terminate() }
        session.gridView.setFrameSize(KiteSessionTestSupport.viewSize)
        try await KiteSessionTestSupport.startAndWait(session)

        let reply = directory.appending(path: "reply")
        let replyPath = try TerminalTestSupport.physicalPath(of: directory) + "/" + reply.lastPathComponent
        KiteSessionTestSupport.type(
            "stty -echo -icanon min 1 time 0; printf '\\033[c'; "
                + "dd bs=1 count=\(expected.count) of='\(replyPath)' 2>/dev/null; stty sane",
            into: session
        )
        let received = try await TerminalTestSupport.waitUntil {
            (try? Data(contentsOf: reply).count) == expected.count // not there yet: keep polling
        }
        #expect(received)
        #expect(try Array(Data(contentsOf: reply)) == expected)
    }

    /// What TerminalCore answers to `CSI c`, taken from a fresh engine (no constant copied into the test).
    static func deviceAttributesReply() -> [UInt8] {
        let engine = TerminalEngine(columns: KiteTerminalDefaults.columns, rows: KiteTerminalDefaults.rows)
        engine.feed(Array("\u{1B}[c".utf8))
        return engine.takeReplies()
    }
}
