import AppKit
import CoreKit
import Foundation
@testable import TerminalKit
import Testing

/// The sessions' side of W2 and A8, with a real `sh` in a temp HOME (no rc files): each engine's view takes drops only
/// while the shell runs (not before the start, not after the exit), a drop on the exited tab types nothing, and the
/// image paste asks the session's own foreground inspection (an idle shell is no agent).
@MainActor
@Suite(.timeLimit(ObservedChange.hangGuard))
struct TerminalTransferSessionTests {
    private static func pasteboardWithFile() -> NSPasteboard {
        let pasteboard = TransferPasteboard.make()
        TransferPasteboard.write(fileURLs: [URL(filePath: "/tmp/a b")], to: pasteboard)
        return pasteboard
    }

    @Test func swiftTermTakesDropsOnlyWhileTheShellRuns() async throws {
        let directory = try TerminalTestSupport.makeTemporaryDirectory()
        defer { try? FileManager.default.removeItem(at: directory) } // test cleanup; failure is harmless
        let pasteboard = Self.pasteboardWithFile()
        defer { pasteboard.releaseGlobally() }
        let session = try TerminalTestSupport.makeSession(TerminalTestSupport.isolatedConfiguration(
            directory: directory, shell: TerminalTestSupport.systemShell()
        ))
        let view = session.terminalView
        #expect(!view.transfer.isAccepting(), "not started")
        try session.start()
        #expect(view.transfer.isAccepting())
        #expect(await view.transfer.agentInForeground() == false, "an idle shell is no agent")
        session.terminate()
        #expect(await ObservedChange.wait { session.exitStatus != nil })
        #expect(!view.transfer.isAccepting(), "exited")
        let info = FakeDraggingInfo(pasteboard: pasteboard)
        #expect(view.draggingEntered(info) == [])
        #expect(!view.performDragOperation(info))
        #expect(!view.transfer.isHighlighted)
    }

    @Test func kiteTakesDropsOnlyWhileTheShellRuns() async throws {
        let directory = try TerminalTestSupport.makeTemporaryDirectory()
        defer { try? FileManager.default.removeItem(at: directory) } // test cleanup; failure is harmless
        let pasteboard = Self.pasteboardWithFile()
        defer { pasteboard.releaseGlobally() }
        let session = try KiteSessionTestSupport.shellSession(in: directory)
        let view = session.gridView
        #expect(!view.transfer.isAccepting(), "not started")
        try await KiteSessionTestSupport.startAndWait(session)
        #expect(view.transfer.isAccepting())
        #expect(await view.transfer.agentInForeground() == false, "an idle shell is no agent")
        session.terminate()
        #expect(await ObservedChange.wait { session.exitStatus != nil })
        #expect(!view.transfer.isAccepting(), "exited")
        let info = FakeDraggingInfo(pasteboard: pasteboard)
        #expect(view.draggingEntered(info) == [])
        #expect(!view.performDragOperation(info))
        #expect(!view.transfer.isHighlighted)
    }
}
