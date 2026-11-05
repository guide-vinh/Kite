/// T7 fuzz sequences (brief T7 round A): mode toggles (DECSET/DECRST of every new mode, the ignored ones and an
/// unknown one; DECKPAM/DECKPNM), DECSCUSR with any number, every reply query, ignored sequences, and OSC / DCS
/// strings carrying `marker`, which must never show up in a reply.
extension ScreenGrammarGenerator {
    enum ReplyConstants {
        /// Put in OSC and DCS payloads; `ScreenFuzzInvariants` checks no reply ever contains it.
        static let marker = "KITEFUZZMARKER"
        static let modes = [1, 5, 9, 12, 1000, 1002, 1003, 1004, 1005, 1006, 1007, 1015, 2004, 2026, 77]
        static let maxCursorStyle = 9
        static let queries = [
            "c", "0c", ">c", "=c", "5n", "6n", "?6n", "15n", ">q", "20t", "21t", "22t", "14t", "0%m", ">4;2m", "?4m",
            "?u", ">1u", "<u", "4$p", "20$p", "?2026$p", "?1$p", "?12$p", "?1049$p", "?77$p",
        ]
        static let dcsRequests = ["$qm", "$qr", "$q q", "$qx", "+q544e", "zz"]
    }

    /// One T7 sequence.
    mutating func replySequence() -> [UInt8] {
        switch grammar.int(0 ... 4) {
        case 0:
            let modes = (0 ..< grammar.int(1 ... 3)).map { _ in String(grammar.pick(ReplyConstants.modes)) }
            return csi("?" + modes.joined(separator: ";") + (grammar.chance(50) ? "h" : "l"))
        case 1:
            return esc(grammar.pick(["=", ">"]))
        case 2:
            return csi("\(grammar.int(0 ... ReplyConstants.maxCursorStyle)) q")
        case 3:
            return csi(grammar.pick(ReplyConstants.queries))
        default:
            return dcs(grammar.pick(ReplyConstants.dcsRequests))
        }
    }

    /// An OSC or DCS string with the marker in its payload, sometimes right after a request introducer.
    mutating func markedString() -> [UInt8] {
        let marker = ReplyConstants.marker
        switch grammar.int(0 ... 3) {
        case 0: return FixtureBytes.osc + Array("2;\(marker)".utf8) + FixtureBytes.bel
        case 1: return FixtureBytes.osc + Array("8;id=\(marker);https://\(marker)/".utf8) + FixtureBytes.st
        case 2: return dcs(grammar.pick(["$q", "+q", "z"]) + marker)
        default: return dcs("$q" + grammar.pick(["m", "r", " q"]) + marker)
        }
    }

    func dcs(_ body: String) -> [UInt8] {
        FixtureBytes.dcs + Array(body.utf8) + FixtureBytes.st
    }
}
