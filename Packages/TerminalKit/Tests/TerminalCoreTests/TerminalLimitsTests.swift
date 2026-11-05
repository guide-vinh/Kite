import TerminalCore
import Testing

struct TerminalLimitsTests {
    @Test func parserLimitsHaveDecidedValues() {
        #expect(TerminalLimits.maxParameters == 32)
        #expect(TerminalLimits.maxParameterValue == 65535)
        #expect(TerminalLimits.maxIntermediates == 4)
        #expect(TerminalLimits.maxOSCPayloadBytes == 4096)
        #expect(TerminalLimits.maxHyperlinkURIBytes == 2048)
        #expect(TerminalLimits.maxDCSPayloadBytes == 4096)
    }

    @Test func screenAndSecurityLimitsHaveDecidedValues() {
        #expect(TerminalLimits.maxScalarsPerCell == 8)
        #expect(TerminalLimits.maxScrollbackBytes == 64 * 1024 * 1024)
        #expect(TerminalLimits.maxTitleLength == 256)
        #expect(TerminalLimits.maxHyperlinks == 4096)
    }

    @Test func screenSizeLimitsHaveDecidedValues() {
        #expect(TerminalLimits.maxColumns == 1024)
        #expect(TerminalLimits.maxRows == 512)
    }

    @Test func styleTableLimitHasDecidedValue() {
        #expect(TerminalLimits.maxStyles == 65536)
    }

    @Test func hyperlinkURIFitsInOSCPayload() {
        #expect(TerminalLimits.maxHyperlinkURIBytes < TerminalLimits.maxOSCPayloadBytes)
    }

    @Test func defaultsHaveDecidedValues() {
        #expect(TerminalDefaults.scrollbackLines == 10000)
        #expect(TerminalDefaults.minScrollbackLines == 1000)
        #expect(TerminalDefaults.maxScrollbackLines == 100_000)
        #expect(TerminalDefaults.tabStopInterval == 8)
    }

    @Test func defaultScrollbackIsWithinItsRange() {
        #expect(TerminalDefaults.minScrollbackLines <= TerminalDefaults.scrollbackLines)
        #expect(TerminalDefaults.scrollbackLines <= TerminalDefaults.maxScrollbackLines)
    }
}
