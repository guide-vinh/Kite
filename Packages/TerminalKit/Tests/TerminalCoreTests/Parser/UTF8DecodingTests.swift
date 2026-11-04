@testable import TerminalCore
import Testing

/// TE-PAR-02 and TE-PAR-03: UTF-8 in ground, split anywhere, and U+FFFD by maximal subparts.
///
/// How the expected U+FFFD counts are derived (Unicode Standard ch. 3, Table 3-7 and "U+FFFD Substitution of Maximal
/// Subparts"): a maximal subpart is the longest prefix of a well-formed sequence that the input contains, or one
/// byte if no well-formed sequence starts with it. Each maximal subpart becomes one U+FFFD; the byte that ended it is
/// then examined afresh. Lead bytes and the allowed second byte: C2–DF→80–BF; E0→A0–BF; E1–EC,EE–EF→80–BF;
/// ED→80–9F; F0→90–BF; F1–F3→80–BF; F4→80–8F; later bytes always 80–BF. C0, C1, F5–FF and lone 80–BF start nothing.
struct UTF8DecodingTests {
    private typealias B = FixtureBytes
    private static let fffd = #"\u{FFFD}"#

    static let valid: [ParserFixture] = [
        ParserFixture("1 byte", [B.text("A")], [#"print "A""#]),
        ParserFixture("2 bytes U+00E9", [[0xC3, 0xA9]], [#"print "\u{E9}""#]),
        ParserFixture("3 bytes U+20AC", [[0xE2, 0x82, 0xAC]], [#"print "\u{20AC}""#]),
        ParserFixture("4 bytes U+1F600", [[0xF0, 0x9F, 0x98, 0x80]], [#"print "\u{1F600}""#]),
        ParserFixture("smallest 4 bytes U+10000", [[0xF0, 0x90, 0x80, 0x80]], [#"print "\u{10000}""#]),
        ParserFixture("largest U+10FFFF", [[0xF4, 0x8F, 0xBF, 0xBF]], [#"print "\u{10FFFF}""#]),
        ParserFixture("U+D7FF below surrogates", [[0xED, 0x9F, 0xBF]], [#"print "\u{D7FF}""#]),
        ParserFixture("U+00A0 is not C1", [[0xC2, 0xA0]], [#"print "\u{A0}""#]),
        ParserFixture("Vietnamese NFC ế", [[0xE1, 0xBA, 0xBF]], [#"print "\u{1EBF}""#]),
        ParserFixture(
            "Vietnamese NFD e + U+0302 + U+0301",
            [[0x65, 0xCC, 0x82, 0xCC, 0x81]],
            [#"print "e\u{302}\u{301}""#]
        ),
        ParserFixture("mixed text", [B.text("Tiếng Việt 中文 😀")], [
            #"print "Ti\u{1EBF}ng Vi\u{1EC7}t \u{4E2D}\u{6587} \u{1F600}""#,
        ]),
        ParserFixture("partial sequence at end waits", [[0xE1, 0xBA]], [], endsInGround: false),
    ]

    /// Each case appends `z` (or a control) to show that decoding recovers right after the ill-formed bytes.
    static let invalid: [ParserFixture] = [
        // 80 cannot start a sequence: 1 maximal subpart.
        ParserFixture("lone continuation 80", [[0x80], B.text("z")], [#"print "\#(fffd)z""#]),
        // C0 is never a lead (overlong); 80 then stands alone: 2.
        ParserFixture("overlong C0 80", [[0xC0, 0x80], B.text("z")], [#"print "\#(fffd)\#(fffd)z""#]),
        // E0 needs A0–BF, so the subpart is <E0>; both 80s stand alone: 3.
        ParserFixture("overlong E0 80 80", [[0xE0, 0x80, 0x80], B.text("z")], [#"print "\#(fffd)\#(fffd)\#(fffd)z""#]),
        // ED needs 80–9F (A0–BF would be a surrogate): <ED>, <A0>, <80>: 3.
        ParserFixture("surrogate ED A0 80", [[0xED, 0xA0, 0x80], B.text("z")], [#"print "\#(fffd)\#(fffd)\#(fffd)z""#]),
        // F4 needs 80–8F (90 would exceed U+10FFFF): <F4>, <90>, <80>, <80>: 4.
        ParserFixture("above U+10FFFF F4 90 80 80", [[0xF4, 0x90, 0x80, 0x80], B.text("z")], [
            #"print "\#(fffd)\#(fffd)\#(fffd)\#(fffd)z""#,
        ]),
        // F5 and FF start nothing: 1 each.
        ParserFixture("F5", [[0xF5], B.text("z")], [#"print "\#(fffd)z""#]),
        ParserFixture("FF", [[0xFF], B.text("z")], [#"print "\#(fffd)z""#]),
        // <E1 80> is a maximal subpart cut short by ESC: 1, then the CSI is parsed normally.
        ParserFixture(
            "truncated E1 80 then ESC [ A",
            [[0xE1, 0x80], B.csi, B.text("A")],
            [#"print "\#(fffd)""#, "csi [] A"]
        ),
        // Same, cut short by LF: 1, then LF executes.
        ParserFixture("truncated E1 80 then LF", [[0xE1, 0x80], B.lf], [#"print "\#(fffd)""#, "execute 0A"]),
        // Cut short by an ASCII letter: 1, then the letter prints.
        ParserFixture("truncated E1 80 41", [[0xE1, 0x80, 0x41]], [#"print "\#(fffd)A""#]),
        // F0 needs 90–BF, so <F0>, <80>, <80>: 3.
        ParserFixture("overlong F0 80 80", [[0xF0, 0x80, 0x80], B.text("z")], [#"print "\#(fffd)\#(fffd)\#(fffd)z""#]),
        // <E1 80> cut by C3 which starts a new sequence: 1, then U+00E9.
        ParserFixture("truncated E1 80 then C3 A9", [[0xE1, 0x80, 0xC3, 0xA9]], [#"print "\#(fffd)\u{E9}""#]),
        // <C3> cut by another C3 (not a continuation byte): 1, then C3 A9 decodes to U+00E9.
        ParserFixture("truncated C3 then C3 A9", [[0xC3, 0xC3, 0xA9]], [#"print "\#(fffd)\u{E9}""#]),
        // <E1 80> cut by CAN: 1, then CAN executes.
        ParserFixture("truncated E1 80 then CAN", [[0xE1, 0x80], B.can], [#"print "\#(fffd)""#, "execute 18"]),
    ]

    @Test(arguments: valid)
    func validUTF8DecodesAtEverySplit(_ fixture: ParserFixture) {
        FixtureRunner.check(fixture)
    }

    @Test(arguments: invalid)
    func invalidUTF8BecomesReplacementCharacters(_ fixture: ParserFixture) {
        FixtureRunner.check(fixture)
    }

    @Test func nfcAndNFDStayDistinctScalars() {
        var parser = VTParser()
        let nfc = parser.feed([0xE1, 0xBA, 0xBF])
        let nfd = parser.feed([0x65, 0xCC, 0x82, 0xCC, 0x81])
        #expect(nfc == [.printRun(["\u{1EBF}"])])
        #expect(nfd == [.printRun(["e", "\u{302}", "\u{301}"])])
    }

    @Test func partialSequenceSurvivesAcrossFeeds() {
        var parser = VTParser()
        let firstTwoBytes = parser.feed([0xF0, 0x9F])
        #expect(firstTwoBytes.isEmpty)
        #expect(!parser.isInGround)
        #expect(parser.bufferedByteCount == 2)
        let thirdByte = parser.feed([0x98])
        #expect(thirdByte.isEmpty)
        let lastByte = parser.feed([0x80])
        #expect(lastByte == [.printRun(["\u{1F600}"])])
        #expect(parser.isInGround)
    }

    @Test func truncatedSequenceAtFeedEndThenTextGivesOneReplacement() {
        var parser = VTParser()
        let partial = parser.feed([0xE1, 0x80])
        #expect(partial.isEmpty)
        let afterPartial = parser.feed(B.text("A"))
        #expect(afterPartial == [.printRun(["\u{FFFD}", "A"])])
    }
}
