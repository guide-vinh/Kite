/// T7 round B fuzz sequences: OSC 0/2 titles (with controls, bidi controls, wide and ZWJ text, over the title cap),
/// title stack pushes and pops past the depth cap, OSC 7 with good and bad URIs, OSC 8 links (shared, anonymous,
/// bad bytes, over the URI cap, closes), OSC 10/11/12 queries and sets, OSC 52 reads and writes, and OSC strings over
/// the payload cap. The marker goes into titles, URIs and clipboard data; it must never appear in a reply.
extension ScreenGrammarGenerator {
    enum OSCConstants {
        static let marker = ReplyConstants.marker
        static let titlePieces = [
            "a", "é", "e\u{301}", "中", " ", "  ", "\u{202E}", "\u{2066}", "\u{200F}", "\u{85}", "\u{9B}", "\u{3000}",
            "👩‍👩‍👧", "\u{FFFD}", marker,
        ]
        /// Up to this many pieces per title: enough to pass `TerminalLimits.maxTitleLength`.
        static let maxTitlePieces = 300
        static let linkIDs = ["", "id=a", "id=b", "id=\(marker)", "x=1:id=a", "id=bad id"]
        static let uris = [
            "https://x/", "https://\(marker)/", "file:///tmp/a", "https://x/ bad", "https://é/", "javascript:x",
        ]
        static let workingDirectories = [
            "file:///tmp/\(marker)", "file://localhost/a%20b", "file://evil.example/x", "file:///a/%1B", "http://x/",
            "file:///a/%ZZ", "file://LOCALHOST/",
        ]
        static let colorItems = ["?", "?;?", "?;?;?;?", "#ffffff", "rgb:1/2/3;?", ""]
        static let clipboardData = ["?", "YQ==", "S0lURUZVWlpNQVJLRVI=", "!!", ""]
        static let maxStackOps = 14
        /// One byte over `TerminalLimits.maxOSCPayloadBytes`: the parser drops the string.
        static let overLimitPayload = 4097
        /// With the 10-byte prefix, two bytes over `TerminalLimits.maxHyperlinkURIBytes`.
        static let overLimitURI = 2040
    }

    /// One T7 round B sequence.
    mutating func oscSequence() -> [UInt8] {
        switch grammar.int(0 ... 8) {
        case 0:
            osc(grammar.pick(["0;", "2;", "1;"]) + title())
        case 1:
            titleStack()
        case 2:
            osc("7;" + grammar.pick(OSCConstants.workingDirectories))
        case 3, 4, 5:
            hyperlink()
        case 6:
            osc(grammar.pick(["10;", "11;", "12;"]) + grammar.pick(OSCConstants.colorItems))
        case 7:
            osc("52;" + grammar.pick(["c", "", "p"]) + ";" + grammar.pick(OSCConstants.clipboardData))
        default:
            osc("2;" + String(repeating: "x", count: OSCConstants.overLimitPayload))
        }
    }

    private mutating func title() -> String {
        (0 ..< grammar.int(0 ... OSCConstants.maxTitlePieces)).map { _ in grammar.pick(OSCConstants.titlePieces) }
            .joined()
    }

    private mutating func titleStack() -> [UInt8] {
        let target = grammar.pick(["", ";0", ";1", ";2", ";3"])
        return (0 ..< grammar.int(1 ... OSCConstants.maxStackOps)).flatMap { _ in
            csi(grammar.pick(["22", "23"]) + target + "t")
        }
    }

    private mutating func hyperlink() -> [UInt8] {
        if grammar.chance(25) {
            return osc("8;;")
        }
        let uri = grammar.chance(10)
            ? "https://x/" + String(repeating: "u", count: OSCConstants.overLimitURI)
            : grammar.pick(OSCConstants.uris)
        let text = Array(grammar.pick(GrammarInputGenerator.validText).utf8)
        return osc("8;" + grammar.pick(OSCConstants.linkIDs) + ";" + uri) + text
    }

    /// `ESC ]` + `body` + BEL or ST.
    private mutating func osc(_ body: String) -> [UInt8] {
        FixtureBytes.osc + Array(body.utf8) + (grammar.chance(50) ? FixtureBytes.bel : FixtureBytes.st)
    }
}
