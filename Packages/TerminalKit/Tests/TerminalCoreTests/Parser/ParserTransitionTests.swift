import Testing

/// TE-PAR-01: at least one fixture per transition class of the DEC parser state diagram.
struct ParserTransitionTests {
    private typealias B = FixtureBytes

    static let groundAndEscape: [ParserFixture] = [
        ParserFixture("ground print", [B.text("hi there")], [#"print "hi there""#]),
        ParserFixture("ground execute", [B.text("a"), B.lf, B.text("b")], [#"print "a""#, "execute 0A", #"print "b""#]),
        ParserFixture("escape dispatch ESC 7", [B.esc, B.text("7")], ["esc 7"]),
        ParserFixture("escape intermediate ESC ( B", [B.esc, B.text("(B")], [#"esc "(" B"#]),
        ParserFixture("escape intermediate ESC # 8", [B.esc, B.text("#8x")], [##"esc "#" 8"##, #"print "x""#]),
        ParserFixture("escape intermediate [ is a plain final", [B.esc, B.text("([")], [#"esc "(" ["#]),
        ParserFixture("ESC ESC restarts the escape", [B.esc, B.esc, B.text("7")], ["esc 7"]),
        ParserFixture("escape + high byte returns to ground", [B.esc, [0xC3, 0xA9]], [#"print "\u{E9}""#]),
        ParserFixture("escape intermediate + high byte", [B.esc, B.text("("), [0xC3, 0xA9]], [#"print "\u{E9}""#]),
        ParserFixture("unfinished escape", [B.esc, B.text("(")], [], endsInGround: false),
    ]

    static let csi: [ParserFixture] = [
        ParserFixture("csi entry dispatch", [B.csi, B.text("A")], ["csi [] A"]),
        ParserFixture("csi entry private marker", [B.csi, B.text("?25h")], ["csi ? [25] h"]),
        ParserFixture("csi param", [B.csi, B.text("12;34H")], ["csi [12;34] H"]),
        ParserFixture("csi intermediate", [B.csi, B.text("2 q")], [#"csi [2] " " q"#]),
        ParserFixture("csi entry intermediate", [B.csi, B.text("!p")], [#"csi [] "!" p"#]),
        ParserFixture("csi ignore: param after intermediate", [B.csi, B.text("1$2pok")], [#"print "ok""#]),
        ParserFixture("csi ignore: marker after param", [B.csi, B.text("1?hok")], [#"print "ok""#]),
        ParserFixture("csi ignore: high byte", [B.csi, B.text("1"), [0xC3, 0xA9], B.text("mok")], [#"print "ok""#]),
        ParserFixture("unfinished csi", [B.csi, B.text("12")], [], endsInGround: false),
    ]

    static let dcs: [ParserFixture] = [
        ParserFixture(
            "dcs entry/param/intermediate/passthrough",
            [B.dcs, B.text("1$qm"), B.st],
            [#"dcs [1] "$" q data "m""#]
        ),
        ParserFixture("dcs entry dispatch, empty data", [B.dcs, B.text("q"), B.st], [#"dcs [] q data """#]),
        ParserFixture(
            "dcs private marker and raw data",
            [B.dcs, B.text(">|"), [0xC3, 0xA9, 0x0A, 0x80], B.st],
            [#"dcs > [] | data "\xC3\xA9\x0A\x80""#]
        ),
        ParserFixture(
            "dcs ignore: marker after param",
            [B.dcs, B.text("1?qdata"), B.st, B.text("ok")],
            [#"print "ok""#]
        ),
        ParserFixture(
            "dcs ignore: param after intermediate",
            [B.dcs, B.text("$1qdata"), B.st, B.text("ok")],
            [#"print "ok""#]
        ),
        ParserFixture("dcs ignore: high byte", [B.dcs, [0xC3], B.text("qdata"), B.st, B.text("ok")], [#"print "ok""#]),
        ParserFixture("unfinished dcs", [B.dcs, B.text("qdata")], [], endsInGround: false),
    ]

    static let strings: [ParserFixture] = [
        ParserFixture("osc with BEL", [B.osc, B.text("0;title"), B.bel], [#"osc bel "0;title""#]),
        ParserFixture("osc with ST", [B.osc, B.text("0;title"), B.st], [#"osc st "0;title""#]),
        ParserFixture("osc keeps raw UTF-8", [B.osc, B.text("2;ế"), B.bel], [#"osc bel "2;\xE1\xBA\xBF""#]),
        ParserFixture("empty osc", [B.osc, B.bel], [#"osc bel """#]),
        ParserFixture("sos content not printed", [B.sos, B.text("hidden"), B.st, B.text("ok")], [#"print "ok""#]),
        ParserFixture("pm content not printed", [B.pm, B.text("hidden"), B.st, B.text("ok")], [#"print "ok""#]),
        ParserFixture("apc content not printed", [B.apc, B.text("hidden"), B.st, B.text("ok")], [#"print "ok""#]),
        ParserFixture("unfinished osc", [B.osc, B.text("0;ti")], [], endsInGround: false),
    ]

    @Test(arguments: groundAndEscape)
    func groundAndEscapeTransitions(_ fixture: ParserFixture) {
        FixtureRunner.check(fixture)
    }

    @Test(arguments: csi)
    func csiTransitions(_ fixture: ParserFixture) {
        FixtureRunner.check(fixture)
    }

    @Test(arguments: dcs)
    func dcsTransitions(_ fixture: ParserFixture) {
        FixtureRunner.check(fixture)
    }

    @Test(arguments: strings)
    func stringTransitions(_ fixture: ParserFixture) {
        FixtureRunner.check(fixture)
    }
}
