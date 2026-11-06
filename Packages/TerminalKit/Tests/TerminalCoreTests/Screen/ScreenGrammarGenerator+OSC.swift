import TerminalCore

/// T7 round B fuzz sequences: OSC 0/2 titles (with controls, bidi controls, wide and ZWJ text, over the title cap),
/// title stack pushes and pops past the depth cap, OSC 7 with good and bad URIs, OSC 8 links (shared, anonymous,
/// bad bytes, closes), OSC 10/11/12 queries and sets, OSC 52 reads and writes. T18: OSC payloads, OSC 8 URIs and ids
/// and OSC 7 paths one below, at and one over their caps (`limitLength`). The marker goes into titles, URIs and
/// clipboard data; it must never appear in a reply.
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
        /// `2;` before a title.
        static let titlePrefix = "2;"
        static let uriPrefix = "https://x/"
        static let idPrefix = "id="
        static let directoryPrefix = "file://"
        /// Percent chance that a link uses a URI, or an id, at its cap (one below, at or one over).
        static let limitLinkPercent = 10
        /// Percent chance that an OSC 7 path is at its cap.
        static let limitDirectoryPercent = 15
    }

    /// One T7 round B sequence.
    mutating func oscSequence() -> [UInt8] {
        switch grammar.int(0 ... 8) {
        case 0:
            osc(grammar.pick(["0;", "2;", "1;"]) + title())
        case 1:
            titleStack()
        case 2:
            workingDirectory()
        case 3, 4, 5:
            hyperlink()
        case 6:
            osc(grammar.pick(["10;", "11;", "12;"]) + grammar.pick(OSCConstants.colorItems))
        case 7:
            osc("52;" + grammar.pick(["c", "", "p"]) + ";" + grammar.pick(OSCConstants.clipboardData))
        default:
            // A whole OSC payload one below, at or one over `maxOSCPayloadBytes`; over it, the parser drops it.
            osc(OSCConstants.titlePrefix + filler(TerminalLimits.maxOSCPayloadBytes, prefix: OSCConstants.titlePrefix))
        }
    }

    /// `limit - 1`, `limit` or `limit + 1`.
    mutating func limitLength(_ limit: Int) -> Int {
        limit + grammar.int(-1 ... 1)
    }

    /// Letters that make `prefix + filler` one below, at or one over `limit` bytes.
    private mutating func filler(_ limit: Int, prefix: String, letter: String = "x") -> String {
        String(repeating: letter, count: limitLength(limit) - prefix.utf8.count)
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

    /// A listed OSC 7 URI, or a local path (`file:///aaa…`) one below, at or one over `maxWorkingDirectoryBytes`.
    private mutating func workingDirectory() -> [UInt8] {
        guard grammar.chance(OSCConstants.limitDirectoryPercent) else {
            return osc("7;" + grammar.pick(OSCConstants.workingDirectories))
        }
        let path = "/" + filler(TerminalLimits.maxWorkingDirectoryBytes, prefix: "/", letter: "a")
        return osc("7;" + OSCConstants.directoryPrefix + path)
    }

    private mutating func hyperlink() -> [UInt8] {
        if grammar.chance(25) {
            return osc("8;;")
        }
        let uri = grammar.chance(OSCConstants.limitLinkPercent)
            ? OSCConstants.uriPrefix + filler(TerminalLimits.maxHyperlinkURIBytes, prefix: OSCConstants.uriPrefix)
            : grammar.pick(OSCConstants.uris)
        let id = grammar.chance(OSCConstants.limitLinkPercent)
            ? OSCConstants.idPrefix + filler(TerminalLimits.maxHyperlinkIDBytes, prefix: "")
            : grammar.pick(OSCConstants.linkIDs)
        let text = Array(grammar.pick(GrammarInputGenerator.validText).utf8)
        return osc("8;" + id + ";" + uri) + text
    }

    /// `ESC ]` + `body` + BEL or ST.
    private mutating func osc(_ body: String) -> [UInt8] {
        FixtureBytes.osc + Array(body.utf8) + (grammar.chance(50) ? FixtureBytes.bel : FixtureBytes.st)
    }
}
