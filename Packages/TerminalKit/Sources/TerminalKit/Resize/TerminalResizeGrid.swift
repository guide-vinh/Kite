/// A grid in cells as a session sends it to its PTY (`TIOCSWINSZ`). The pixel size is not part of it: each engine
/// derives the pixels from the cells it sends (the Kite engine sends none), so equal grids mean
/// an equal window size.
struct TerminalResizeGrid: Equatable, Sendable {
    let columns: Int
    let rows: Int
}
