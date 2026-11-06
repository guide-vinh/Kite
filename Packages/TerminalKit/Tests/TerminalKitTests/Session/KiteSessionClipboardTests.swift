import AppKit
import CoreKit
import Foundation
import TerminalCore
@testable import TerminalKit
import Testing

/// TE-SEC-01 and TE-SEC-02 on the Kite engine, integrated (brief T18 fix rounds 2 and 3): OSC 52 writes and a read
/// fed through the session's own output pump never reach its grid view's pasteboard, and the read gets no reply.
/// The session's grid view uses a private named pasteboard (never `.general`). The session is not started: replies
/// wait in the pump until a writer is attached, so they are exactly what the PTY would get.
@MainActor
struct KiteSessionClipboardTests {
    private static let escape = "\u{1B}"
    private static let bell = "\u{07}"
    private static let cursorPositionQuery = escape + "[6n"

    private static func osc(_ body: String) -> String {
        escape + "]" + body + bell
    }

    /// A fresh engine's reply to the cursor position query alone (the cursor at home, as in the session).
    private static func cursorPositionReply() -> [UInt8] {
        let engine = TerminalEngine(columns: KiteTerminalDefaults.columns, rows: KiteTerminalDefaults.rows)
        engine.feed(Array(cursorPositionQuery.utf8))
        return engine.takeReplies()
    }

    private static func strings(of pasteboard: NSPasteboard) -> [String?] {
        (pasteboard.pasteboardItems ?? []).map { $0.string(forType: .string) }
    }

    @Test func oscFiftyTwoNeverReachesThePasteboardAndTheReadGetsNoReply() throws {
        let expectedReply = Self.cursorPositionReply()
        try #require(!expectedReply.isEmpty)
        let pasteboard = NSPasteboard(name: NSPasteboard.Name("kite.test.\(UUID().uuidString)"))
        defer { pasteboard.releaseGlobally() }
        pasteboard.clearContents()
        pasteboard.setString("kite-test-previous", forType: .string)
        let changeCount = pasteboard.changeCount
        let savedStrings = Self.strings(of: pasteboard)
        let configuration = try TerminalTestSupport.isolatedConfiguration(
            directory: FileManager.default.temporaryDirectory, shell: TerminalTestSupport.systemShell()
        )
        let session = KiteSessionTestSupport.makeSession(configuration, pasteboard: pasteboard)
        try #require(session.gridView.pasteboard === pasteboard)

        let payload = Data("kite-osc52-should-never-land".utf8).base64EncodedString()
        let stream = Self.osc("52;c;" + payload) + Self.osc("52;;" + payload) + Self.osc("52;c;?")
            + Self.osc("2;after") + Self.cursorPositionQuery
        Array(stream.utf8).withUnsafeBytes { session.pump.deliver($0) }
        session.applyHostChanges()

        // TE-SEC-01: the writes changed nothing.
        #expect(pasteboard.changeCount == changeCount)
        #expect(Self.strings(of: pasteboard) == savedStrings)
        // TE-SEC-02: only the cursor report (positive control) is waiting for the PTY; nothing answers `52;c;?`.
        let replies = session.pump.waitingReplies
        #expect(replies.bytes == expectedReply)
        #expect(replies.droppedCount == 0)
        // Positive control: the parser got past the OSC 52 sequences.
        #expect(session.title == "after")
    }
}
