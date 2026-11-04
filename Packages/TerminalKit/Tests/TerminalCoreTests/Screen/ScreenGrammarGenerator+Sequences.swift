extension ScreenGrammarGenerator {
    /// DECSET or DECRST of 47, 1047, 1048 or 1049.
    mutating func alternateScreen() -> [UInt8] {
        let mode = grammar.pick([47, 1047, 1048, 1049])
        return csi("?\(mode)" + (grammar.chance(50) ? "h" : "l"))
    }

    /// DECSTBM with random margins: missing, 0, inside, past the screen, or inverted.
    mutating func scrollRegion() -> [UInt8] {
        switch grammar.int(0 ... 3) {
        case 0: csi("r")
        case 1: csi("\(grammar.int(0 ... Constants.maxPosition))r")
        default: csi("\(grammar.int(0 ... Constants.maxPosition));\(grammar.int(0 ... Constants.maxPosition))r")
        }
    }

    /// A G0/G1 designation (`0`, `B`, or an unsupported `A`), or SO / SI.
    mutating func charset() -> [UInt8] {
        switch grammar.int(0 ... 2) {
        case 0: grammar.chance(50) ? ScreenInput.so : ScreenInput.si
        default: esc(grammar.pick(["(", ")"]) + grammar.pick(["0", "B", "A"]))
        }
    }

    /// HTS, TBC with a random selector, CHT or CBT with a random count.
    mutating func tabs() -> [UInt8] {
        let count = grammar.int(0 ... Constants.maxPosition)
        switch grammar.int(0 ... 3) {
        case 0: return esc("H")
        case 1: return csi("\(grammar.int(0 ... 4))g")
        case 2: return csi("\(count)I") + ScreenInput.ht
        default: return csi("\(count)Z")
        }
    }

    /// Characters (some that DEC Special Graphics replaces, and a wide one) each followed by several combining marks
    /// or ZWJ / VS16, sometimes then CR, so one row collects many clusters.
    mutating func markedText() -> [UInt8] {
        var text = ""
        for _ in 0 ..< grammar.int(1 ... Constants.maxRepeat) {
            text += grammar.pick(["e", "a", "q", "中", "x"])
            for _ in 0 ..< grammar.int(0 ... Constants.maxMarks) {
                text += grammar.pick(["\u{301}", "\u{302}", "\u{200D}", "\u{FE0F}"])
            }
        }
        return Array(text.utf8) + (grammar.chance(50) ? ScreenInput.cr : [])
    }

    func csi(_ body: String) -> [UInt8] {
        FixtureBytes.csi + Array(body.utf8)
    }

    func esc(_ body: String) -> [UInt8] {
        FixtureBytes.esc + Array(body.utf8)
    }
}
