import TerminalCore
import Testing

/// TE-IN-13: focus reports only with mode 1004.
struct FocusEncoderTests {
    @Test func focusInWithReporting() {
        #expect(FocusEncoder.encode(focused: true, reportingEnabled: true) == [0x1B, 0x5B, 0x49])
    }

    @Test func focusOutWithReporting() {
        #expect(FocusEncoder.encode(focused: false, reportingEnabled: true) == [0x1B, 0x5B, 0x4F])
    }

    @Test func nothingWithoutReporting() {
        #expect(FocusEncoder.encode(focused: true, reportingEnabled: false) == [])
        #expect(FocusEncoder.encode(focused: false, reportingEnabled: false) == [])
    }
}
