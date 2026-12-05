import CoreKit
import Testing

/// CHATSEND: the bytes of the keys the Chat composer presses: Return submits (CR, never LF), Stop interrupts (ESC).
struct TerminalSessionKeyTests {
    @Test func returnIsCarriageReturn() {
        #expect(TerminalSessionKey.returnKey.bytes == [0x0D])
    }

    @Test func escapeIsTheEscapeByteAlone() {
        #expect(TerminalSessionKey.escape.bytes == [0x1B], "no CSI after it: a lone ESC is Claude Code's interrupt")
    }

    /// AUDIT3 RN6: the Run panel's Stop is Control-C.
    @Test func interruptIsControlC() {
        #expect(TerminalSessionKey.interrupt.bytes == [0x03])
    }

    @Test func everyKeyIsOneByte() {
        #expect(TerminalSessionKey.allCases.allSatisfy { $0.bytes.count == 1 })
    }
}
