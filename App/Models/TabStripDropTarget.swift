import CoreGraphics

/// Where a dragged tab drops in a horizontal tab strip (DRAGTABS, ADR 2026-12-03-terminal-tabs-drag-between-strips):
/// the slot under the pointer, the strip index a reorder moves the tab to, and where the insertion line is drawn. Pure,
/// over the chips' frames in the strip's coordinates (in strip order).
enum TabStripDropTarget {
    /// The slot (0…`chipFrames.count`) the pointer at `x` points at: before the first chip whose middle is right of it.
    static func slot(forX x: CGFloat, chipFrames: [CGRect]) -> Int {
        chipFrames.count(where: { x > $0.midX })
    }

    /// The index a tab at `source` ends at when dropped into `slot` of its own strip of `count` tabs; `nil` for its own
    /// place (the slot before or after it) or an index out of range (nothing to do).
    static func destination(from source: Int, toSlot slot: Int, count: Int) -> Int? {
        guard (0 ..< count).contains(source), (0 ... count).contains(slot), slot != source, slot != source + 1 else {
            return nil
        }
        return slot > source ? slot - 1 : slot
    }

    /// The horizontal centre of the insertion line for `slot`: halfway in the gap between two chips, or `spacing / 2`
    /// beyond the first / last chip at the ends; `leadingX` in a strip without chips; `nil` for a slot out of range.
    static func lineX(forSlot slot: Int, chipFrames: [CGRect], spacing: CGFloat, leadingX: CGFloat) -> CGFloat? {
        guard (0 ... chipFrames.count).contains(slot) else {
            return nil
        }
        guard let first = chipFrames.first, let last = chipFrames.last else {
            return leadingX
        }
        if slot == 0 {
            return first.minX - spacing / 2
        }
        if slot == chipFrames.count {
            return last.maxX + spacing / 2
        }
        return (chipFrames[slot - 1].maxX + chipFrames[slot].minX) / 2
    }

    /// `all` with the elements `isMember` picks put in `order`, in the places those elements held (the others keep
    /// theirs). Used to reorder one strip's terminals in the panel's single list of every terminal. `order` must hold
    /// exactly the picked elements; otherwise `all` is returned unchanged.
    static func filling<Element>(
        _ all: [Element], where isMember: (Element) -> Bool, with order: [Element]
    ) -> [Element] {
        let places = all.indices.filter { isMember(all[$0]) }
        guard places.count == order.count else {
            return all
        }
        var result = all
        for (place, element) in zip(places, order) {
            result[place] = element
        }
        return result
    }
}
