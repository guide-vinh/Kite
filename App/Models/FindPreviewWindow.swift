import CoreGraphics

/// Which lines of a Find in Files preview excerpt the pane shows: as many whole lines as its height fits (never a line
/// cut at the top or bottom edge), the match line centred, pinned to the first or last line at the file's start or
/// end. Pure.
enum FindPreviewWindow {
    /// The whole lines of `lineHeight` that fit in `height` with at least `inset` above and below; at least one (the
    /// match line) however small the pane.
    static func lineCount(height: CGFloat, lineHeight: CGFloat, inset: CGFloat) -> Int {
        guard lineHeight > 0 else {
            return 1
        }
        let room = (height - 2 * inset) / lineHeight
        guard room.isFinite, room >= 1 else {
            return 1
        }
        return Int(room.rounded(.down))
    }

    /// The `count` lines (fewer when `available` is shorter) of `available` around `matchLine`: centred on it (one
    /// more line below when `count` is even), shifted to stay inside `available`. `nil` when `matchLine` is not in
    /// `available`.
    static func visibleLines(matchLine: Int, available: ClosedRange<Int>, count: Int) -> ClosedRange<Int>? {
        guard available.contains(matchLine) else {
            return nil
        }
        let shown = min(max(count, 1), available.count)
        let centred = matchLine - (shown - 1) / 2
        let lower = max(available.lowerBound, min(centred, available.upperBound - shown + 1))
        return lower ... lower + shown - 1
    }

    /// The space above the first line: `inset` plus half of the room that `lineCount` whole lines leave, so a pane
    /// full of lines has the same space above and below them (a short file's lines start at the same place).
    static func topPadding(height: CGFloat, lineHeight: CGFloat, inset: CGFloat) -> CGFloat {
        let fitting = CGFloat(lineCount(height: height, lineHeight: lineHeight, inset: inset))
        let spare = height - 2 * inset - fitting * lineHeight
        return inset + max(0, (spare / 2).rounded(.down))
    }
}
