/// How one box-drawing or block-element character is drawn as paths and rects (TE-REN-03).
enum TerminalBoxShape: Sendable, Equatable {
    /// Straight arms from the edges to the centre; `dashes` > 0 splits the (straight) line into that many dashes.
    case lines(TerminalBoxArms, dashes: Int)
    /// A light rounded corner.
    case arc(TerminalBoxCorner)
    /// Light diagonals: `rising` from bottom left to top right (`╱`), `falling` from top left to bottom right (`╲`).
    case diagonals(rising: Bool, falling: Bool)
    /// Solid rectangles in the foreground colour.
    case blocks([TerminalBoxEighths])
    /// The whole cell in the foreground colour at this opacity (`░ ▒ ▓`).
    case shade(opacity: Double)
    /// Light lines of the technical line symbols (`⎸ ⎹ ⎺ ⎻ ⎼ ⎽ ⎾ ⎿`).
    case rules([TerminalBoxRule])
}
