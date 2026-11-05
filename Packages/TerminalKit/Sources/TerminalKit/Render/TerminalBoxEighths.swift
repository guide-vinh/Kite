/// A rectangle of a block element (U+2580–U+259F) in eighths of the cell: x from the left edge, y from the top,
/// each 0…`TerminalBoxLayout.eighths`.
struct TerminalBoxEighths: Sendable, Equatable {
    let minX: Int
    let minY: Int
    let maxX: Int
    let maxY: Int

    private static let full = TerminalBoxLayout.eighths
    private static let half = TerminalBoxLayout.eighths / 2

    static func lower(_ eighths: Int) -> Self {
        Self(minX: 0, minY: full - eighths, maxX: full, maxY: full)
    }

    static func upper(_ eighths: Int) -> Self {
        Self(minX: 0, minY: 0, maxX: full, maxY: eighths)
    }

    static func left(_ eighths: Int) -> Self {
        Self(minX: 0, minY: 0, maxX: eighths, maxY: full)
    }

    static func right(_ eighths: Int) -> Self {
        Self(minX: full - eighths, minY: 0, maxX: full, maxY: full)
    }

    static let upperLeft = Self(minX: 0, minY: 0, maxX: half, maxY: half)
    static let upperRight = Self(minX: half, minY: 0, maxX: full, maxY: half)
    static let lowerLeft = Self(minX: 0, minY: half, maxX: half, maxY: full)
    static let lowerRight = Self(minX: half, minY: half, maxX: full, maxY: full)
}
