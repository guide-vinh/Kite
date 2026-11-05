import CoreGraphics

/// Drag-to-reorder arithmetic of the rail (project rail spec §2 "Dragging", §3), pure and tested.
///
/// A *slot* is a gap between rows: slot 0 is above the first row, slot `n` below the last of `n` rows. The pointer is
/// in slot `k` when it is below the vertical middles of exactly `k` rows. Dropping row `s` into slot `k` moves it to
/// index `k` when `k < s`, or `k - 1` when `k > s` (the row itself leaves its old place); slots `s` and `s + 1` are
/// its own place, so the move is a no-op.
enum ProjectRailDropTarget {
    /// The frames of `count` rows stacked from `top` with `rowHeight` and `gap`, in the stack's coordinates (x and
    /// width are not used by the arithmetic: zero).
    static func rowFrames(count: Int, top: CGFloat, rowHeight: CGFloat, gap: CGFloat) -> [CGRect] {
        (0 ..< max(0, count)).map { index in
            CGRect(x: 0, y: top + CGFloat(index) * (rowHeight + gap), width: 0, height: rowHeight)
        }
    }

    /// The slot (0…`rowFrames.count`) the pointer at `y` points at; 0 without rows.
    static func slot(forY y: CGFloat, rowFrames: [CGRect]) -> Int {
        rowFrames.count(where: { y > $0.midY })
    }

    /// The `moveProject(_:by:)` offset that drops the row at `source` into `slot`; 0 for its own place or a slot out
    /// of range (nothing to do).
    static func offset(from source: Int, toSlot slot: Int, count: Int) -> Int {
        guard (0 ..< count).contains(source), (0 ... count).contains(slot) else {
            return 0
        }
        let destination = slot > source ? slot - 1 : slot
        return destination - source
    }

    /// The vertical centre of the insertion line for `slot`: halfway in the gap between two rows, or `gap / 2` beyond
    /// the first / last row at the ends; `nil` without rows or for a slot out of range.
    static func lineY(forSlot slot: Int, rowFrames: [CGRect], gap: CGFloat) -> CGFloat? {
        guard let first = rowFrames.first, let last = rowFrames.last, (0 ... rowFrames.count).contains(slot) else {
            return nil
        }
        if slot == 0 {
            return first.minY - gap / 2
        }
        if slot == rowFrames.count {
            return last.maxY + gap / 2
        }
        return (rowFrames[slot - 1].maxY + rowFrames[slot].minY) / 2
    }
}
