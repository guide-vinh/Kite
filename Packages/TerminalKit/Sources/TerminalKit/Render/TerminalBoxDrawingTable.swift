/// The shape of every character of U+2500–U+259F (TE-REN-03): one table entry per scalar, drawn by
/// `TerminalBoxPainter` instead of the font so neighbouring cells join edge to edge.
///
/// Line characters (U+2500–U+257F) are coded as four arm weights in the order up, right, down, left (`.` none,
/// `l` light, `h` heavy, `d` double), optionally followed by a dash count (`2`, `3`, `4`); `(dr`, `(dl`, `(ul`, `(ur`
/// are the rounded corners and `/`, `\`, `X` the diagonals.
enum TerminalBoxDrawingTable {
    /// The shape of `scalar`, or nil when it is not a box-drawing or block-element character.
    static func shape(for scalar: Unicode.Scalar) -> TerminalBoxShape? {
        let value = scalar.value
        if TerminalBoxLayout.lineScalars.contains(value) {
            return lineShapes[Int(value - TerminalBoxLayout.lineScalars.lowerBound)]
        }
        if TerminalBoxLayout.blockScalars.contains(value) {
            return blockShapes[Int(value - TerminalBoxLayout.blockScalars.lowerBound)]
        }
        if TerminalBoxLayout.technicalScalars.contains(value) {
            return technicalShapes[Int(value - TerminalBoxLayout.technicalScalars.lowerBound)]
        }
        return nil
    }

    /// `⎸ ⎹` edge lines, the scan lines `⎺ ⎻ ⎼ ⎽`, and the corners `⎾ ⎿`: a stem on the centre line from edge to edge
    /// with an arm to the right along the top or the bottom edge.
    private static let technicalShapes: [TerminalBoxShape] = {
        let edge = TerminalBoxLayout.eighths
        let stem = TerminalBoxRule(isHorizontal: false, eighths: nil, fromCentre: false)
        let edges = [0, edge].map {
            TerminalBoxShape.rules([TerminalBoxRule(isHorizontal: false, eighths: $0, fromCentre: false)])
        }
        let scanLines = TerminalBoxLayout.scanLineEighths.map {
            TerminalBoxShape.rules([TerminalBoxRule(isHorizontal: true, eighths: $0, fromCentre: false)])
        }
        let corners = [0, edge].map {
            TerminalBoxShape.rules([stem, TerminalBoxRule(isHorizontal: true, eighths: $0, fromCentre: true)])
        }
        return edges + scanLines + corners
    }()

    private static let lineShapes: [TerminalBoxShape?] = lineCodes.map(parse)

    // swiftformat:disable all
    private static let lineCodes: [String] = [
        ".l.l", ".h.h", "l.l.", "h.h.", ".l.l3", ".h.h3", "l.l.3", "h.h.3",   // 2500
        ".l.l4", ".h.h4", "l.l.4", "h.h.4", ".ll.", ".hl.", ".lh.", ".hh.",   // 2508
        "..ll", "..lh", "..hl", "..hh", "ll..", "lh..", "hl..", "hh..",       // 2510
        "l..l", "l..h", "h..l", "h..h", "lll.", "lhl.", "hll.", "llh.",       // 2518
        "hlh.", "hhl.", "lhh.", "hhh.", "l.ll", "l.lh", "h.ll", "l.hl",       // 2520
        "h.hl", "h.lh", "l.hh", "h.hh", ".lll", ".llh", ".hll", ".hlh",       // 2528
        ".lhl", ".lhh", ".hhl", ".hhh", "ll.l", "ll.h", "lh.l", "lh.h",       // 2530
        "hl.l", "hl.h", "hh.l", "hh.h", "llll", "lllh", "lhll", "lhlh",       // 2538
        "hlll", "llhl", "hlhl", "hllh", "hhll", "llhh", "lhhl", "hhlh",       // 2540
        "lhhh", "hlhh", "hhhl", "hhhh", ".l.l2", ".h.h2", "l.l.2", "h.h.2",   // 2548
        ".d.d", "d.d.", ".dl.", ".ld.", ".dd.", "..ld", "..dl", "..dd",       // 2550
        "ld..", "dl..", "dd..", "l..d", "d..l", "d..d", "ldl.", "dld.",       // 2558
        "ddd.", "l.ld", "d.dl", "d.dd", ".dld", ".ldl", ".ddd", "ld.d",       // 2560
        "dl.l", "dd.d", "ldld", "dldl", "dddd", "(dr", "(dl", "(ul",          // 2568
        "(ur", "/", "\\", "X", "...l", "l...", ".l..", "..l.",                // 2570
        "...h", "h...", ".h..", "..h.", ".h.l", "l.h.", ".l.h", "h.l.",       // 2578
    ]

    private static let blockShapes: [TerminalBoxShape?] = [
        .blocks([.upper(4)]), .blocks([.lower(1)]), .blocks([.lower(2)]), .blocks([.lower(3)]),          // 2580
        .blocks([.lower(4)]), .blocks([.lower(5)]), .blocks([.lower(6)]), .blocks([.lower(7)]),          // 2584
        .blocks([.lower(8)]), .blocks([.left(7)]), .blocks([.left(6)]), .blocks([.left(5)]),             // 2588
        .blocks([.left(4)]), .blocks([.left(3)]), .blocks([.left(2)]), .blocks([.left(1)]),              // 258C
        .blocks([.right(4)]), .shade(opacity: TerminalBoxLayout.lightShadeOpacity),                     // 2590
        .shade(opacity: TerminalBoxLayout.mediumShadeOpacity), .shade(opacity: TerminalBoxLayout.darkShadeOpacity),
        .blocks([.upper(1)]), .blocks([.right(1)]), .blocks([.lowerLeft]), .blocks([.lowerRight]),       // 2594
        .blocks([.upperLeft]), .blocks([.upperLeft, .lowerLeft, .lowerRight]),                          // 2598
        .blocks([.upperLeft, .lowerRight]), .blocks([.upperLeft, .upperRight, .lowerLeft]),
        .blocks([.upperLeft, .upperRight, .lowerRight]), .blocks([.upperRight]),                        // 259C
        .blocks([.upperRight, .lowerLeft]), .blocks([.upperRight, .lowerLeft, .lowerRight]),
    ]
    // swiftformat:enable all

    private static func parse(_ code: String) -> TerminalBoxShape? {
        switch code {
        case "(dr": return .arc(.downRight)
        case "(dl": return .arc(.downLeft)
        case "(ul": return .arc(.upLeft)
        case "(ur": return .arc(.upRight)
        case "/": return .diagonals(rising: true, falling: false)
        case "\\": return .diagonals(rising: false, falling: true)
        case "X": return .diagonals(rising: true, falling: true)
        default:
            guard let arms = TerminalBoxArms(code: code.prefix(TerminalBoxLayout.armCount)) else {
                return nil
            }
            let dashes = Int(code.dropFirst(TerminalBoxLayout.armCount)) ?? 0
            return .lines(arms, dashes: dashes)
        }
    }
}
