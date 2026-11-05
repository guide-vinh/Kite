import CoreKit
import Darwin
import Foundation
@testable import TerminalKit
import Testing

/// TE-PTY-05: the slave starts with `IUTF8`, `VERASE` = DEL and canonical mode with echo, and Backspace in a line
/// editor erases a whole UTF-8 character (Vietnamese input).
struct PseudoTerminalTermiosTests {
    /// ASCII DEL, what the Backspace key sends (`VERASE`).
    private static let delete: UInt8 = 0x7F
    /// "ế": three bytes in UTF-8. Without `IUTF8`, one DEL would erase only its last byte.
    private static let multiByteCharacter = "ế"

    @Test func termiosDefaultsAreApplied() async throws {
        let environment = try await PTYTestEnvironment()
        defer { environment.removeDirectory() }
        let recorder = PseudoTerminalRecorder()
        try await recorder.run(environment.shellCommand("stty -a; echo DONE_$((6*7)); sleep 100")) { terminal in
            let done = try await recorder.waitForOutput("DONE_42")
            try #require(done, "output: \(recorder.output)")
            #expect(recorder.output.contains("iutf8"), "output: \(recorder.output)")
            #expect(recorder.output.contains("erase = ^?"), "output: \(recorder.output)")
            #expect(!recorder.output.contains("-iutf8"), "output: \(recorder.output)")

            let slave = try terminal.master.openSlaveWithoutControllingTerminal()
            defer { close(slave) }
            var settings = termios()
            try #require(tcgetattr(slave, &settings) == 0)
            #expect(settings.c_iflag & tcflag_t(IUTF8) != 0)
            #expect(settings.c_lflag & tcflag_t(ICANON | ECHO) == tcflag_t(ICANON | ECHO))
            #expect(settings.c_oflag & tcflag_t(ONLCR) != 0)
            #expect(settings.c_cflag & tcflag_t(CSIZE) == tcflag_t(CS8))
            let erase = withUnsafeBytes(of: settings.c_cc) { $0[Int(VERASE)] }
            #expect(erase == Self.delete)
        }
    }

    @Test func utf8BackspaceErasesWholeCharacter() async throws {
        let environment = try await PTYTestEnvironment()
        defer { environment.removeDirectory() }
        let recorder = PseudoTerminalRecorder()
        let script = "echo READY_$((6*7)); IFS= read -r line; printf 'LINE<%s>\\n' \"$line\"; sleep 100"
        try await recorder.run(environment.shellCommand(script)) { terminal in
            let ready = try await recorder.waitForOutput("READY_42")
            try #require(ready, "output: \(recorder.output)")
            try terminal.write(Array(Self.multiByteCharacter.utf8) + [Self.delete] + Array("x\n".utf8))
            let echoed = try await recorder.waitForOutput("LINE<")
            #expect(echoed, "output: \(recorder.output)")
            #expect(recorder.output.contains("LINE<x>"), "output: \(recorder.output)")
        }
    }
}
