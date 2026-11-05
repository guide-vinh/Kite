/// A rectangle in whole device pixels from a cell's top-left corner (x right, y down).
struct TerminalBoxPixelRect: Sendable, Equatable {
    let minX: Int
    let minY: Int
    let maxX: Int
    let maxY: Int
}
