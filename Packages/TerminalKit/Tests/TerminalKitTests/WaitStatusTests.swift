import CoreKit
import Darwin
@testable import TerminalKit
import Testing

struct WaitStatusTests {
    /// Raw status words as `waitpid` produces them (exit code in bits 8–15, signal in bits 0–6).
    @Test(arguments: [
        (Int32(0x0000), TerminalExitStatus.exited(0)),
        (Int32(0x0700), TerminalExitStatus.exited(7)),
        (Int32(0xFF00), TerminalExitStatus.exited(255)),
        (SIGTERM, TerminalExitStatus.signaled(SIGTERM)),
        (SIGKILL, TerminalExitStatus.signaled(SIGKILL)),
        (SIGHUP, TerminalExitStatus.signaled(SIGHUP)),
        (Int32(0x80) | SIGSEGV, TerminalExitStatus.signaled(SIGSEGV)), // core-dump flag set
        (Int32(0x137F), TerminalExitStatus.unknown), // stopped by SIGSTOP, not terminated
    ])
    func decodesRawStatus(raw: Int32, expected: TerminalExitStatus) {
        #expect(WaitStatus.decode(raw) == expected)
    }

    @Test func exitSevenIsNotReportedAsRawWord() {
        #expect(WaitStatus.decode(7 << 8) == .exited(7))
        #expect(WaitStatus.decode(7 << 8) != .exited(1792))
    }

    @Test func nilIsUnknown() {
        #expect(WaitStatus.decode(nil) == .unknown)
    }
}
