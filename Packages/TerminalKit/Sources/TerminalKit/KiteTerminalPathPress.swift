import TerminalCore

/// A ⌘-press on a `path:line[:col]` in the SwiftTerm view (brief 49 P3): the pressed cell (column, absolute buffer
/// row) and the location under it, or an image path (G11). The link opens on a release over the same cell.
struct KiteTerminalPathPress: Equatable {
    let column: Int
    let row: Int
    let location: TerminalPathLocation?
    var image: TerminalImagePath?

    init(column: Int, row: Int, location: TerminalPathLocation? = nil, image: TerminalImagePath? = nil) {
        self.column = column
        self.row = row
        self.location = location
        self.image = image
    }
}
