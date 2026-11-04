import Testing

/// The four behaviours the Lead decided in T3 fix round 1 (all follow the DEC parser diagram). Each has its own
/// named test so a change to one of them fails a test with that behaviour's name.
struct DecidedBehaviourTests {
    private typealias B = FixtureBytes
    private static let fffd = #"\u{FFFD}"#

    /// A misplaced marker (`?` after `1`) or a parameter byte after an intermediate sends the DCS to DCS ignore.
    static let c0InDCSIgnore: [ParserFixture] = [
        ParserFixture("LF inside DCS ignore", [B.dcs, B.text("1?q"), B.lf, B.text("x"), B.st, B.text("ok")], [
            #"print "ok""#,
        ]),
        ParserFixture("BEL and BS inside DCS ignore", [B.dcs, B.text("?1?q"), [0x07, 0x08], B.st, B.text("ok")], [
            #"print "ok""#,
        ]),
        ParserFixture("LF right after entering DCS ignore", [B.dcs, B.text("1?"), B.lf, B.st, B.text("ok")], [
            #"print "ok""#,
        ]),
    ]

    static let belInSosPmApc: [ParserFixture] = [
        ParserFixture("BEL does not end SOS", [B.sos, B.text("a"), B.bel, B.text("b"), B.st, B.text("ok")], [
            #"print "ok""#,
        ]),
        ParserFixture("BEL does not end PM", [B.pm, B.text("a"), B.bel, B.text("b"), B.st, B.text("ok")], [
            #"print "ok""#,
        ]),
        ParserFixture("BEL does not end APC", [B.apc, B.text("a"), B.bel, B.text("b"), B.st, B.text("ok")], [
            #"print "ok""#,
        ]),
        ParserFixture("BEL ends OSC", [B.osc, B.text("0;t"), B.bel, B.text("ok")], [
            #"osc bel "0;t""#, #"print "ok""#,
        ]),
    ]

    static let c0InDCSHeader: [ParserFixture] = [
        ParserFixture("LF inside DCS entry", [B.dcs, B.lf, B.text("q"), B.st], ["execute 0A", #"dcs [] q data """#]),
        ParserFixture("LF inside DCS param", [B.dcs, B.text("1"), B.lf, B.text("q"), B.st], [
            "execute 0A", #"dcs [1] q data """#,
        ]),
        ParserFixture("BEL inside DCS intermediate", [B.dcs, B.text("1$"), B.bel, B.text("qm"), B.st], [
            "execute 07", #"dcs [1] "$" q data "m""#,
        ]),
    ]

    static let delEndsPartialUTF8: [ParserFixture] = [
        // <F0 9F 98> is a maximal subpart of a 4-byte sequence, cut by DEL: 1 U+FFFD, then DEL is ignored.
        ParserFixture("truncated F0 9F 98 then DEL", [[0xF0, 0x9F, 0x98], B.del, B.text("z")], [
            #"print "\#(fffd)z""#,
        ]),
        // <C3> is a maximal subpart of a 2-byte sequence, cut by DEL: 1 U+FFFD, DEL ignored, C3 A9 → U+00E9.
        ParserFixture("truncated C3 then DEL then C3 A9", [[0xC3], B.del, [0xC3, 0xA9]], [
            #"print "\#(fffd)\u{E9}""#,
        ]),
        // DEL ends the partial sequence even when it is the last byte; nothing more is printed.
        ParserFixture("truncated E1 80 then DEL at end", [[0xE1, 0x80], B.del], [#"print "\#(fffd)""#]),
    ]

    @Test(arguments: c0InDCSIgnore)
    func c0InsideDCSIgnoreIsIgnored(_ fixture: ParserFixture) {
        FixtureRunner.check(fixture)
    }

    @Test(arguments: belInSosPmApc)
    func belDoesNotEndSosPmApc(_ fixture: ParserFixture) {
        FixtureRunner.check(fixture)
    }

    @Test(arguments: c0InDCSHeader)
    func c0InsideDCSHeaderIsExecuted(_ fixture: ParserFixture) {
        FixtureRunner.check(fixture)
    }

    @Test(arguments: delEndsPartialUTF8)
    func deleteEndsPartialUTF8Sequence(_ fixture: ParserFixture) {
        FixtureRunner.check(fixture)
    }
}
