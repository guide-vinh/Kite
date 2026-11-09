import Darwin
import Foundation
@testable import TerminalKit
import Testing

/// Engine: SwiftTerm, a real shell on a real PTY. The terminal's `IUTF8` flag is on, so an erase in cooked mode (a
/// program reading a line without its own line editor) removes a whole multi-byte letter (TE-PTY-05 for this engine).
@MainActor
@Suite(.timeLimit(ObservedChange.hangGuard))
struct SwiftTermUTF8EraseTests {
    private static let delete: UInt8 = 0x7F

    private func session(in directory: URL) throws -> SwiftTermSession {
        let configuration = try TerminalTestSupport.isolatedConfiguration(
            directory: directory,
            shell: TerminalTestSupport.systemShell()
        )
        let session = TerminalTestSupport.makeSession(configuration)
        try session.start()
        return session
    }

    private func screen(_ session: SwiftTermSession) -> String {
        let terminal = session.terminalView.getTerminal()
        return (0 ..< terminal.rows)
            .map { row in
                String((0 ..< terminal.cols).map { terminal.getCharacter(col: $0, row: row) ?? " " })
            }
            .joined(separator: "\n")
    }

    @Test func thePTYHasIUTF8SetAfterTheShellStarts() throws {
        let directory = try TerminalTestSupport.makeTemporaryDirectory()
        defer { try? FileManager.default.removeItem(at: directory) } // test cleanup; failure is harmless
        let session = try session(in: directory)
        defer { session.terminate() }
        let master = try #require(session.terminalView.process?.childfd)
        var settings = termios()
        #expect(tcgetattr(master, &settings) == 0)
        #expect(settings.c_iflag & tcflag_t(IUTF8) != 0)
    }

    @Test func aCookedModeEraseRemovesAWholeLetter() async throws {
        let directory = try TerminalTestSupport.makeTemporaryDirectory()
        defer { try? FileManager.default.removeItem(at: directory) } // test cleanup; failure is harmless
        let session = try session(in: directory)
        defer { session.terminate() }
        let view = session.terminalView
        // `L%sNE` so the echoed command itself never contains the marker the test waits for.
        view.send(txt: "echo READY_$((6*7)); IFS= read -r line; printf 'L%sNE<%s>\\n' I \"$line\"\n")
        #expect(try await TerminalTestSupport.waitUntil { screen(session).contains("READY_42") })
        view.send(data: (Array("ế".utf8) + [Self.delete] + Array("x\n".utf8))[...])
        #expect(try await TerminalTestSupport.waitUntil { screen(session).contains("LINE<") })
        let lines = screen(session).split(separator: "\n").filter { $0.contains("LINE") || $0.contains("READY") }
        #expect(screen(session).contains("LINE<x>"), "\(lines)")
    }
}
