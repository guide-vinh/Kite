import Foundation

/// Where a range of a `DiffSplitText` falls: which column, which row, and the range in that column's own text.
struct DiffSplitPlace: Sendable, Equatable {
    enum Side: Int, Sendable, Equatable {
        case old
        case new
    }

    let side: Side
    let row: Int
    let range: NSRange
}
