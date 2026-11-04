@testable import TerminalCore
import Testing

/// TE-PAR-05: the 7-bit C1 forms `ESC @`…`ESC _`, and decoded U+0080–U+009F dropped.
struct C1ControlTests {
    private typealias B = FixtureBytes

    /// What each `ESC Fe` (0x40–0x5F) does, followed by `xy` and ST so string introducers are closed.
    private func expectedActions(forFinal final: UInt8) -> [String] {
        let text = #"print "xy""#
        switch final {
        case UInt8(ascii: "P"): return [#"dcs [] x data "y""#]
        case UInt8(ascii: "X"), UInt8(ascii: "^"), UInt8(ascii: "_"): return []
        case UInt8(ascii: "["): return ["csi [] x", #"print "y""#]
        case UInt8(ascii: "\\"): return [text]
        case UInt8(ascii: "]"): return [#"osc st "xy""#]
        default: return ["esc \(String(UnicodeScalar(final)))", text]
        }
    }

    @Test func everySevenBitC1Form() {
        for final in UInt8(0x40) ... 0x5F {
            let fixture = ParserFixture("ESC 0x\(String(final, radix: 16))", [B.esc, [final], B.text("xy"), B.st], [])
            let actions = FixtureRunner.run(fixture.bytes, splits: []).actions
            #expect(ActionFormatter.format(actions) == expectedActions(forFinal: final), "\(fixture.name)")
        }
    }

    static let fixtures: [ParserFixture] = [
        // U+009B (CSI as a code point) is dropped: "2J" prints and no CSI happens.
        ParserFixture("decoded U+009B then 2J", [[0xC2, 0x9B], B.text("2J")], [#"print "2J""#]),
        ParserFixture("decoded U+0090 (DCS) then text", [[0xC2, 0x90], B.text("q"), B.st], [#"print "q""#]),
        ParserFixture("decoded U+009D (OSC) then text", [[0xC2, 0x9D], B.text("0;t"), B.bel], [
            #"print "0;t""#, "execute 07",
        ]),
        ParserFixture("lone ST", [B.st, B.text("ok")], [#"print "ok""#]),
        ParserFixture("ESC P opens DCS", [B.dcs, B.text("1;2|data"), B.st], [#"dcs [1;2] | data "data""#]),
    ]

    @Test(arguments: fixtures)
    func c1Fixtures(_ fixture: ParserFixture) {
        FixtureRunner.check(fixture)
    }

    @Test func everyDecodedC1CodePointIsDropped() {
        for value in UInt8(0x80) ... 0x9F {
            var parser = VTParser()
            let actions = parser.feed([0xC2, value] + B.text("a"))
            #expect(actions == [.printRun(["a"])], "U+00\(String(value, radix: 16))")
        }
    }
}
