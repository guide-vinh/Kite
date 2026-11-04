/// T6 fuzz sequences (brief T6 item 9): SGR in every form, valid and malformed; ED 3; long LF runs.
extension ScreenGrammarGenerator {
    enum SGRConstants {
        static let maxParameters = 6
        /// Plain codes, including unknown ones and the extended-colour introducers without their values.
        static let codes = [
            0, 1, 2, 3, 4, 5, 6, 7, 8, 9, 21, 22, 23, 24, 25, 27, 28, 29, 30, 37, 38, 39, 40, 47, 48, 49, 53, 55, 58,
            59, 90, 97, 100, 107, 10, 60, 99, 256, 65535,
        ]
        /// Colour values reach past 255 to hit the "ignored" rule.
        static let maxColorValue = 300
        static let maxLineFeeds = 48
    }

    /// One SGR sequence: a few parameters, each a plain code, an extended colour (semicolon or colon form, valid or
    /// malformed), an underline sub-style, or empty; sometimes with a private marker or an intermediate (not SGR).
    mutating func sgr() -> [UInt8] {
        let count = grammar.int(0 ... SGRConstants.maxParameters)
        let body = (0 ..< count).map { _ in sgrParameter() }.joined(separator: ";")
        let prefix = grammar.chance(5) ? grammar.pick([">", "?"]) : ""
        let suffix = grammar.chance(5) ? " " : ""
        return csi(prefix + body + suffix + "m")
    }

    /// ED 3 or a run of line feeds (fills the scrollback up to its caps).
    mutating func scrollbackSequence() -> [UInt8] {
        if grammar.chance(30) {
            return csi("3J")
        }
        return Array(repeating: ScreenInput.lf[0], count: grammar.int(1 ... SGRConstants.maxLineFeeds))
    }

    private mutating func sgrParameter() -> String {
        switch grammar.int(0 ... 5) {
        case 0: ""
        case 1: "4:\(grammar.int(0 ... 7))"
        case 2: extendedSemicolon()
        case 3: extendedColon()
        default: String(grammar.pick(SGRConstants.codes))
        }
    }

    private mutating func colorValue() -> String {
        grammar.chance(10) ? "" : String(grammar.int(0 ... SGRConstants.maxColorValue))
    }

    /// `38;5;n` / `48;2;r;g;b` / `58;…`, sometimes cut short or with an unknown kind.
    private mutating func extendedSemicolon() -> String {
        let code = grammar.pick(["38", "48", "58"])
        let kind = grammar.pick(["5", "2", "2", "7", ""])
        let values = (0 ..< grammar.int(0 ... 3)).map { _ in colorValue() }
        return ([code, kind] + values).joined(separator: ";")
    }

    /// `38:5:n`, `38:2:r:g:b`, `38:2::r:g:b`, `38:2:cs:r:g:b`, or too few / too many values.
    private mutating func extendedColon() -> String {
        let code = grammar.pick(["38", "48", "58"])
        let kind = grammar.pick(["5", "2", "2", "3"])
        let values = (0 ..< grammar.int(0 ... 5)).map { _ in colorValue() }
        return ([code, kind] + values).joined(separator: ":")
    }
}
