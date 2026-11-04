import Testing

/// TE-PAR-04: C0 is executed inside sequences without disturbing them; CAN and SUB abort; ESC inside a string
/// begins ST; DEL is ignored everywhere.
struct ControlByteTests {
    private typealias B = FixtureBytes

    static let executeInsideSequences: [ParserFixture] = [
        ParserFixture("LF inside CSI", [B.csi, B.text("1"), B.lf, B.text("2H")], ["execute 0A", "csi [12] H"]),
        ParserFixture("BEL inside CSI entry", [B.csi, B.bel, B.text("?25l")], ["execute 07", "csi ? [25] l"]),
        ParserFixture("LF inside CSI intermediate", [B.csi, B.text("2 "), B.lf, B.text("q")], [
            "execute 0A", #"csi [2] " " q"#,
        ]),
        ParserFixture(
            "LF inside CSI ignore",
            [B.csi, B.text("1?"), B.lf, B.text("hok")],
            ["execute 0A", #"print "ok""#]
        ),
        ParserFixture("LF inside escape", [B.esc, B.lf, B.text("7")], ["execute 0A", "esc 7"]),
        ParserFixture("LF inside escape intermediate", [B.esc, B.text("("), B.lf, B.text("B")], [
            "execute 0A", #"esc "(" B"#,
        ]),
        ParserFixture("C0 inside DCS data is data", [B.dcs, B.text("qa"), B.lf, B.text("b"), B.st], [
            #"dcs [] q data "a\x0Ab""#,
        ]),
        ParserFixture(
            "C0 inside OSC is ignored",
            [B.osc, B.text("0;a"), B.lf, B.text("b"), B.bel],
            [#"osc bel "0;ab""#]
        ),
    ]

    static let abort: [ParserFixture] = [
        ParserFixture("CAN aborts CSI", [B.csi, B.text("12"), B.can, B.text("ok")], ["execute 18", #"print "ok""#]),
        ParserFixture("SUB aborts CSI", [B.csi, B.text("?1"), B.sub, B.text("ok")], ["execute 1A", #"print "ok""#]),
        ParserFixture("CAN aborts escape", [B.esc, B.text("("), B.can, B.text("B")], ["execute 18", #"print "B""#]),
        ParserFixture("CAN aborts OSC", [B.osc, B.text("0;t"), B.can, B.text("ok")], ["execute 18", #"print "ok""#]),
        ParserFixture("SUB aborts OSC", [B.osc, B.text("0;t"), B.sub, B.text("ok")], ["execute 1A", #"print "ok""#]),
        ParserFixture(
            "CAN aborts DCS data",
            [B.dcs, B.text("1$qm"), B.can, B.text("ok")],
            ["execute 18", #"print "ok""#]
        ),
        ParserFixture(
            "SUB aborts DCS header",
            [B.dcs, B.text("1$"), B.sub, B.text("ok")],
            ["execute 1A", #"print "ok""#]
        ),
        ParserFixture(
            "CAN aborts DCS ignore",
            [B.dcs, B.text("1?q"), B.can, B.text("ok")],
            ["execute 18", #"print "ok""#]
        ),
        ParserFixture("SUB aborts APC", [B.apc, B.text("x"), B.sub, B.text("ok")], ["execute 1A", #"print "ok""#]),
        ParserFixture("CAN after ESC inside OSC", [B.osc, B.text("0;t"), B.esc, B.can, B.text("ok")], [
            "execute 18", #"print "ok""#,
        ]),
        ParserFixture("CAN and SUB in ground execute", [B.can, B.sub], ["execute 18", "execute 1A"]),
    ]

    static let escapeInsideStrings: [ParserFixture] = [
        ParserFixture("ESC 7 inside OSC drops it", [B.osc, B.text("0;t"), B.esc, B.text("7ok")], [
            "esc 7", #"print "ok""#,
        ]),
        ParserFixture("ESC [ inside OSC starts CSI", [B.osc, B.text("0;t"), B.csi, B.text("A")], ["csi [] A"]),
        ParserFixture("ESC ESC inside OSC", [B.osc, B.text("0;t"), B.esc, B.esc, B.text("7")], ["esc 7"]),
        ParserFixture("ESC LF inside OSC", [B.osc, B.text("t"), B.esc, B.lf, B.text("7")], ["execute 0A", "esc 7"]),
        ParserFixture(
            "ESC x inside DCS drops it",
            [B.dcs, B.text("qm"), B.esc, B.text("7ok")],
            ["esc 7", #"print "ok""#]
        ),
        ParserFixture("ESC x inside SOS", [B.sos, B.text("m"), B.esc, B.text("7ok")], ["esc 7", #"print "ok""#]),
        ParserFixture("ESC x inside DCS ignore", [B.dcs, B.text("?1?q"), B.esc, B.text("7")], ["esc 7"]),
        ParserFixture("ESC at feed end inside OSC waits", [B.osc, B.text("t"), B.esc], [], endsInGround: false),
    ]

    static let deleteIgnored: [ParserFixture] = [
        ParserFixture("DEL in ground", [B.text("a"), B.del, B.text("b")], [#"print "ab""#]),
        ParserFixture("DEL in escape", [B.esc, B.del, B.text("7")], ["esc 7"]),
        ParserFixture("DEL in CSI", [B.csi, B.text("1"), B.del, B.text("2H")], ["csi [12] H"]),
        ParserFixture("DEL in DCS header and data", [B.dcs, B.del, B.text("qa"), B.del, B.text("b"), B.st], [
            #"dcs [] q data "ab""#,
        ]),
        ParserFixture("DEL in OSC", [B.osc, B.text("0;a"), B.del, B.text("b"), B.bel], [#"osc bel "0;ab""#]),
    ]

    @Test(arguments: executeInsideSequences)
    func c0IsExecutedInsideSequences(_ fixture: ParserFixture) {
        FixtureRunner.check(fixture)
    }

    @Test(arguments: abort)
    func canAndSubAbort(_ fixture: ParserFixture) {
        FixtureRunner.check(fixture)
    }

    @Test(arguments: escapeInsideStrings)
    func escapeInsideStringBeginsST(_ fixture: ParserFixture) {
        FixtureRunner.check(fixture)
    }

    @Test(arguments: deleteIgnored)
    func deleteIsIgnored(_ fixture: ParserFixture) {
        FixtureRunner.check(fixture)
    }
}
