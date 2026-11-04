@testable import TerminalCore
import Testing

/// TE-PAR-06: parameters, empty (default) values, colon sub-parameters, and where a private marker is allowed.
struct ParameterParsingTests {
    private typealias B = FixtureBytes

    private func parseCSI(_ body: String) -> CSISequence? {
        var parser = VTParser()
        let actions = parser.feed(B.csi + B.text(body))
        guard actions.count == 1, case let .csi(sequence) = actions.first else {
            return nil
        }
        return sequence
    }

    @Test func emptyFirstParameter() {
        let sequence = parseCSI(";5H")
        #expect(sequence?.parameters == [CSIParameter(value: nil), CSIParameter(value: 5)])
        #expect(sequence?.final == UInt8(ascii: "H"))
    }

    @Test func emptyLastParameter() {
        #expect(parseCSI("5;H")?.parameters == [CSIParameter(value: 5), CSIParameter(value: nil)])
    }

    @Test func truecolorWithEmptyColourSpaceSubParameter() {
        let expected = [CSIParameter(value: 38, subParameters: [2, nil, 1, 2, 3])]
        #expect(parseCSI("38:2::1:2:3m")?.parameters == expected)
    }

    @Test func curlyUnderline() {
        #expect(parseCSI("4:3m")?.parameters == [CSIParameter(value: 4, subParameters: [3])])
    }

    @Test func noParameters() {
        let sequence = parseCSI("m")
        #expect(sequence?.parameters == [])
        #expect(sequence?.privateMarker == nil)
    }

    @Test func mixedParametersAndSubParameters() {
        let expected = [
            CSIParameter(value: 1),
            CSIParameter(value: 38, subParameters: [5, 196]),
            CSIParameter(value: 4, subParameters: [3]),
        ]
        #expect(parseCSI("1;38:5:196;4:3m")?.parameters == expected)
    }

    @Test func zeroAndLeadingZeros() {
        #expect(parseCSI("0;007m")?.parameters == [CSIParameter(value: 0), CSIParameter(value: 7)])
    }

    @Test func leadingColonGivesEmptyParameterWithSubParameter() {
        #expect(parseCSI(":5m")?.parameters == [CSIParameter(value: nil, subParameters: [5])])
    }

    @Test func onlySeparators() {
        #expect(parseCSI(";m")?.parameters == [CSIParameter(value: nil), CSIParameter(value: nil)])
    }

    @Test func privateMarkerAsFirstByte() {
        for marker in ["<", "=", ">", "?"] {
            let sequence = parseCSI("\(marker)1;2c")
            #expect(sequence?.privateMarker == UInt8(ascii: Unicode.Scalar(marker) ?? "?"), "\(marker)")
            #expect(sequence?.parameters == [CSIParameter(value: 1), CSIParameter(value: 2)])
        }
    }

    @Test func dcsParametersUseTheSameRules() {
        var parser = VTParser()
        let actions = parser.feed(B.dcs + B.text(";5:1q") + B.st)
        let expected = DCSString(
            parameters: [CSIParameter(value: nil), CSIParameter(value: 5, subParameters: [1])],
            final: UInt8(ascii: "q")
        )
        #expect(actions == [.dcs(expected)])
    }

    static let misplacedMarkers: [ParserFixture] = [
        ParserFixture("marker after a parameter", [B.csi, B.text("1?hok")], [#"print "ok""#]),
        ParserFixture("second marker", [B.csi, B.text("??hok")], [#"print "ok""#]),
        ParserFixture("marker after a separator", [B.csi, B.text("?1;>hok")], [#"print "ok""#]),
        ParserFixture("marker after an intermediate", [B.csi, B.text(" ?qok")], [#"print "ok""#]),
        ParserFixture("DCS marker after a parameter", [B.dcs, B.text("1>qdata"), B.st, B.text("ok")], [#"print "ok""#]),
    ]

    @Test(arguments: misplacedMarkers)
    func misplacedPrivateMarkerIgnoresTheSequence(_ fixture: ParserFixture) {
        FixtureRunner.check(fixture)
    }
}
