import AppKit
import CoreKit
import Foundation
@testable import TerminalKit
import Testing

/// TE-SEQ-37 until Q4 (brief T14), end to end on the system `sh`: a program writes the kitty keyboard query
/// (`CSI ? u`) then DA1 (`CSI c`), as kitty-aware programs probe, and reads exactly as many bytes as the DA1 reply
/// (taken from a fresh engine) has, blocking (`stty min 1 time 0`), so no read timeout can end it early. Those bytes
/// are exactly the DA1 reply: the emulator answers sequences in order, so any reply to `CSI ? u` would arrive before
/// DA1's and change them. The test's overall wait is the only timeout.
@MainActor
@Suite(.timeLimit(ObservedChange.hangGuard))
struct KiteSessionKittyQueryTests {
    @Test func kittyQueryThenDeviceAttributesGetsOnlyTheDeviceAttributesReply() async throws {
        let expected = KiteSessionEchoTests.deviceAttributesReply()
        try #require(!expected.isEmpty)
        let directory = try TerminalTestSupport.makeTemporaryDirectory()
        defer { try? FileManager.default.removeItem(at: directory) } // test cleanup; failure is harmless
        let session = try KiteSessionTestSupport.shellSession(in: directory)
        defer { session.terminate() }
        session.gridView.setFrameSize(KiteSessionTestSupport.viewSize)
        try await KiteSessionTestSupport.startAndWait(session)

        let physical = try TerminalTestSupport.physicalPath(of: directory)
        let reply = directory.appending(path: "reply")
        let done = directory.appending(path: "done")
        KiteSessionTestSupport.type(
            "stty -echo -icanon min 1 time 0; printf '\\033[?u\\033[c'; "
                + "dd bs=1 count=\(expected.count) of='\(physical)/reply' 2>/dev/null; stty sane; "
                + ": > '\(physical)/done'",
            into: session
        )
        let finished = try await TerminalTestSupport.waitUntil {
            FileManager.default.fileExists(atPath: done.path(percentEncoded: false))
        }
        #expect(finished)
        #expect(try Array(Data(contentsOf: reply)) == expected)
    }
}
