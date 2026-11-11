import TerminalCore

/// A ⌘-press on a `path:line[:col]` in the SwiftTerm view (brief 49 P3): the pressed cell (column, absolute buffer
/// row) and the location under it. The link opens on a release over the same cell.
struct KiteTerminalPathPress: Equatable {
    let column: Int
    let row: Int
    let location: TerminalPathLocation
}
