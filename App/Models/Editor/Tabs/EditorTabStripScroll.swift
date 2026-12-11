import CoreGraphics

/// The overflowing editor strip as a row of whole chips (EDSTRIP, crossmode b6: after a relaunch the strip rested with
/// a cut chip at its leading edge next to "»"). Overflowing chips all have the strip's minimum width
/// (`TerminalTabStripLayout`), so the scroll viewport is as wide as the most whole chips that fit the room before the
/// "»" button (`TerminalPillRow`), and the strip rests on chip boundaries: every chip it shows at rest is whole.
/// Positions are counted in chips: a resting position is the chip at the viewport's leading edge. Pure
/// (`EditorTabStripScrollTests`).
struct EditorTabStripScroll: Equatable {
    let row: TerminalPillRow

    /// - Parameters:
    ///   - chipWidth: every chip's width while the strip overflows (its layout's `tabMaximumWidth`).
    ///   - count: the number of chips.
    ///   - spacing: the gap between two chips.
    ///   - room: the width for the viewport (the strip's room less the "»" button).
    init(chipWidth: CGFloat, count: Int, spacing: CGFloat, room: CGFloat) {
        row = TerminalPillRow(widths: Array(repeating: chipWidth, count: max(0, count)), spacing: spacing, room: room)
    }

    /// The viewport's width: the most whole chips that fit, and the gaps between them.
    var viewportWidth: CGFloat {
        row.viewportWidth
    }

    /// The content offset of a resting position.
    func offset(firstIndex: Int) -> CGFloat {
        row.offset(firstIndex: firstIndex)
    }

    /// The resting position nearest to a content offset; `nil` (no offset reported yet): the first.
    func restingFirstIndex(offset: CGFloat?) -> Int {
        offset.map(row.restingFirstIndex(offset:)) ?? 0
    }

    /// Whether a content offset is a resting position (every shown chip whole); `nil` is the first layout's.
    func isResting(offset: CGFloat?) -> Bool {
        guard let offset else {
            return true
        }
        return abs(offset - self.offset(firstIndex: row.restingFirstIndex(offset: offset))) < Layout.measureTolerance
    }

    /// The resting position that shows chip `selected` whole with the least scrolling from `current`: `current`
    /// itself when it shows it, else the one with `selected` at the edge it came in from. Without a selection,
    /// `current` kept within range.
    func firstIndex(revealing selected: Int?, from current: Int) -> Int {
        let first = row.clamped(firstIndex: current)
        guard let selected, (0 ..< row.count).contains(selected), row.visibleCount > 0 else {
            return first
        }
        let shown = row.visibleRange(firstIndex: first)
        if shown.contains(selected) {
            return first
        }
        let target = selected < shown.lowerBound ? selected : selected - row.visibleCount + 1
        return row.clamped(firstIndex: target)
    }

    /// A resting position as the scroll view's anchor along the row (0: the first chip at the leading edge, 1: the
    /// last chip at the trailing edge): the strip's initial scroll position, which SwiftUI applies in the first layout
    /// pass (a relaunch shows the selected chip without a later scroll).
    func anchorX(firstIndex: Int) -> CGFloat {
        let scrollable = row.contentWidth - viewportWidth
        guard scrollable > 0 else {
            return 0
        }
        return min(1, offset(firstIndex: firstIndex) / scrollable)
    }
}
