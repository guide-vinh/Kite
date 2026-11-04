@testable import TerminalCore
import Testing

/// TE-PAR-07: every limit at its value (dispatched) and one over (dropped), each followed by text that must print.
struct ParserLimitTests {
    private typealias B = FixtureBytes
    private static let after = B.text("ok")
    private static let okAction = #"print "ok""#
    private static let maxParameters = TerminalLimits.maxParameters
    private static let maxIntermediates = TerminalLimits.maxIntermediates

    /// `count` parameters `1;1;…;1`.
    private static func parameterList(_ count: Int) -> [UInt8] {
        B.text(Array(repeating: "1", count: count).joined(separator: ";"))
    }

    /// One parameter `1` with `count - 1` sub-parameters, `count` numbers in total.
    private static func subParameterList(_ count: Int) -> [UInt8] {
        B.text(Array(repeating: "1", count: count).joined(separator: ":"))
    }

    private static func renderedParameters(_ count: Int) -> String {
        "[" + Array(repeating: "1", count: count).joined(separator: ";") + "]"
    }

    static let sequenceFixtures: [ParserFixture] = [
        ParserFixture("32 parameters", [B.csi, parameterList(maxParameters), B.text("m"), after], [
            "csi \(renderedParameters(maxParameters)) m", okAction,
        ]),
        ParserFixture("33 parameters", [B.csi, parameterList(maxParameters + 1), B.text("m"), after], [okAction]),
        ParserFixture("32 numbers with sub-parameters", [B.csi, subParameterList(maxParameters), B.text("m"), after], [
            "csi [\(Array(repeating: "1", count: maxParameters).joined(separator: ":"))] m", okAction,
        ]),
        ParserFixture(
            "33 numbers with sub-parameters",
            [B.csi, subParameterList(maxParameters + 1), B.text("m"), after],
            [okAction]
        ),
        ParserFixture(
            "33 trailing empty parameters",
            [B.csi, B.repeated(";", count: maxParameters), B.text("m"), after],
            [okAction]
        ),
        ParserFixture("4 escape intermediates", [B.esc, B.repeated("(", count: maxIntermediates), B.text("B"), after], [
            #"esc "((((" B"#, okAction,
        ]),
        ParserFixture(
            "5 escape intermediates",
            [B.esc, B.repeated("(", count: maxIntermediates + 1), B.text("B"), after],
            [okAction]
        ),
        ParserFixture(
            "4 CSI intermediates",
            [B.csi, B.text("1"), B.repeated("!", count: maxIntermediates), B.text("p"), after],
            [
                #"csi [1] "!!!!" p"#, okAction,
            ]
        ),
        ParserFixture(
            "5 CSI intermediates",
            [B.csi, B.text("1"), B.repeated("!", count: maxIntermediates + 1), B.text("p"), after],
            [okAction]
        ),
        ParserFixture(
            "5 DCS intermediates",
            [B.dcs, B.repeated("$", count: maxIntermediates + 1), B.text("qm"), B.st, after],
            [okAction]
        ),
        ParserFixture(
            "33 DCS parameters",
            [B.dcs, parameterList(maxParameters + 1), B.text("qm"), B.st, after],
            [okAction]
        ),
    ]

    @Test(arguments: sequenceFixtures)
    func sequenceLimits(_ fixture: ParserFixture) {
        FixtureRunner.check(fixture)
    }

    @Test(arguments: [
        ("65535", TerminalLimits.maxParameterValue),
        ("65536", TerminalLimits.maxParameterValue),
        ("999999999999", TerminalLimits.maxParameterValue),
        (String(repeating: "9", count: 200), TerminalLimits.maxParameterValue),
        ("65534", 65534),
    ])
    func parameterValuesClamp(_ digits: String, _ expected: Int) {
        var parser = VTParser()
        let actions = parser.feed(B.csi + B.text("\(digits);4:\(digits)m") + Self.after)
        let parameters = [CSIParameter(value: expected), CSIParameter(value: 4, subParameters: [expected])]
        #expect(actions == [.csi(CSISequence(parameters: parameters, final: UInt8(ascii: "m"))), .printRun(["o", "k"])])
    }

    static let stringFixtures: [ParserFixture] = [
        ParserFixture(
            "OSC at 4096 bytes",
            [B.osc, B.repeated("a", count: TerminalLimits.maxOSCPayloadBytes), B.bel, after],
            [
                "osc bel \"\(String(repeating: "a", count: TerminalLimits.maxOSCPayloadBytes))\"", okAction,
            ]
        ),
        ParserFixture(
            "OSC at 4097 bytes",
            [B.osc, B.repeated("a", count: TerminalLimits.maxOSCPayloadBytes + 1), B.st, after],
            [okAction]
        ),
        ParserFixture(
            "DCS at 4096 bytes",
            [B.dcs, B.text("q"), B.repeated("d", count: TerminalLimits.maxDCSPayloadBytes), B.st, after],
            [
                "dcs [] q data \"\(String(repeating: "d", count: TerminalLimits.maxDCSPayloadBytes))\"", okAction,
            ]
        ),
        ParserFixture(
            "DCS at 4097 bytes",
            [B.dcs, B.text("q"), B.repeated("d", count: TerminalLimits.maxDCSPayloadBytes + 1), B.st, after],
            [okAction]
        ),
    ]

    @Test(arguments: stringFixtures)
    func stringLimits(_ fixture: ParserFixture) {
        FixtureRunner.check(fixture)
    }

    @Test func overLimitStringStopsBuffering() {
        var parser = VTParser()
        _ = parser.feed(B.osc + B.repeated("a", count: TerminalLimits.maxOSCPayloadBytes * 4))
        #expect(parser.bufferedByteCount <= TerminalLimits.maxOSCPayloadBytes)
        #expect(!parser.isInGround)
        let afterTerminator = parser.feed(B.bel + Self.after)
        #expect(afterTerminator == [.printRun(["o", "k"])])
        #expect(parser.isInGround)
        #expect(parser.bufferedByteCount == 0)
    }

    @Test func overLimitParametersStopStoring() {
        var parser = VTParser()
        _ = parser.feed(B.csi + Self.parameterList(Self.maxParameters * 10))
        #expect(parser.bufferedByteCount <= TerminalLimits.maxParameters)
    }
}
