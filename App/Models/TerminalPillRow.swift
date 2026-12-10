import CoreGraphics

/// The overflowing terminal strip's pills as a row of pills of their own widths (step 50 W5: pills fit their titles),
/// for a viewport that shows only whole pills. Positions are counted in pills: a resting position is the pill at the
/// viewport's leading edge, and from each one the viewport shows as many whole pills as fit `room`. The viewport is
/// the widest such run (so the buttons after it never move while the strip scrolls); where fewer pills fill it, the
/// strip masks the room after them (`shownWidth(firstIndex:)`). With equal widths this is the step 42 geometry: every
/// position shows the same number of pills and the viewport is exactly that many. Pure.
struct TerminalPillRow: Equatable {
    /// Each pill's width, in strip order.
    let widths: [CGFloat]
    let spacing: CGFloat
    /// Each pill's leading edge in the row, and one more entry: the row's width plus one gap.
    let starts: [CGFloat]
    /// The viewport's width: the widest run of whole pills shown at a resting position (0 when no pill fits).
    let viewportWidth: CGFloat
    /// The last resting position: the first one that shows the last pill.
    let maximumFirstIndex: Int
    /// The number of whole pills shown at each resting position (`0 ... maximumFirstIndex`).
    private let shownCounts: [Int]

    /// Summed widths may differ from `room` by floating-point rounding alone; such a run still fits.
    private static let rounding: CGFloat = 0.001

    init(widths: [CGFloat], spacing: CGFloat, room: CGFloat) {
        self.widths = widths
        self.spacing = spacing
        var starts: [CGFloat] = [0]
        for width in widths {
            starts.append((starts.last ?? 0) + width + spacing)
        }
        self.starts = starts
        let fitting = widths.indices.map { first in
            var count = 0
            while first + count < widths.count,
                  starts[first + count + 1] - starts[first] - spacing <= room + Self.rounding
            {
                count += 1
            }
            return count
        }
        let last = fitting.indices.first { $0 + fitting[$0] == widths.count && fitting[$0] > 0 } ?? 0
        let shown = Array(fitting.prefix(last + 1))
        maximumFirstIndex = last
        shownCounts = shown
        viewportWidth = shown.indices.map { first in
            shown[first] > 0 ? starts[first + shown[first]] - starts[first] - spacing : 0
        }.max() ?? 0
    }

    var count: Int {
        widths.count
    }

    /// The most whole pills a resting position shows.
    var visibleCount: Int {
        shownCounts.max() ?? 0
    }

    /// `firstIndex` kept within `0 ... maximumFirstIndex`.
    func clamped(firstIndex: Int) -> Int {
        min(max(0, firstIndex), maximumFirstIndex)
    }

    /// The pills shown whole at a resting position.
    func visibleRange(firstIndex: Int) -> Range<Int> {
        let first = clamped(firstIndex: firstIndex)
        return first ..< first + (shownCounts.indices.contains(first) ? shownCounts[first] : 0)
    }

    /// The width the shown pills take at a resting position (and the gaps between them).
    func shownWidth(firstIndex: Int) -> CGFloat {
        let visible = visibleRange(firstIndex: firstIndex)
        return visible.isEmpty ? 0 : starts[visible.upperBound] - starts[visible.lowerBound] - spacing
    }

    /// The content offset of a resting position.
    func offset(firstIndex: Int) -> CGFloat {
        starts[clamped(firstIndex: firstIndex)]
    }

    /// The resting position nearest to a content offset (where a scroll comes to rest).
    func restingFirstIndex(offset: CGFloat) -> Int {
        (0 ... maximumFirstIndex).min { abs(starts[$0] - offset) < abs(starts[$1] - offset) } ?? 0
    }

    /// The room the scrolled content takes after the last pill, so the last resting position can bring its pill to
    /// the viewport's leading edge (pills of different widths need not end the row on a resting position).
    var trailingPadding: CGFloat {
        max(0, contentWidth - rowWidth)
    }

    /// The scrolled content's width: the pills and the trailing padding.
    var contentWidth: CGFloat {
        max(rowWidth, starts[maximumFirstIndex] + viewportWidth)
    }

    /// The pills and the gaps between them.
    private var rowWidth: CGFloat {
        max(0, (starts.last ?? 0) - spacing)
    }
}
