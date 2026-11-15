import CoreGraphics

/// The terminal strip's geometry, including the overflow mode (brief 42 Peer 6): no pill is ever drawn cut at rest.
/// While the pills fit (`TerminalTabStripLayout`), they sit inline and shrink to their minimum width with truncated
/// titles before anything scrolls. Once `count × minimum + gaps` no longer fits next to the header buttons, the pills
/// scroll at their minimum width in a viewport exactly `visibleCount` pills (and the gaps between them) wide, and
/// scrolling rests on pill boundaries, so every visible pill is whole. An edge past which pills are hidden shows a
/// fade, and the overflow button (`TerminalTabOverflowMenu`, fix round 1) lists the hidden pills; its width comes out
/// of the viewport. The selected pill never sits under a fade: `firstIndex(revealing:from:)` prefers a resting position
/// that keeps it clear of both edges, and an edge whose pill is the selected one does not fade (with one or two
/// visible pills there may be no such position; the overflow button is then the sign). Positions are counted in pills:
/// `firstIndex` is the pill at the viewport's leading edge at rest.
struct TerminalTabStripOverflow: Equatable {
    /// The inline/overflow decision and the pills' widest width (the same rule as the editor band's).
    let layout: TerminalTabStripLayout
    /// The number of pills.
    let count: Int
    /// The pills the strip shows whole: all of them while they fit; in overflow as many minimum-width pills as fit
    /// before the buttons (0 when not even one does: then no pill shows rather than a cut one).
    let visibleCount: Int
    /// The scroll viewport's width in overflow: `visibleCount` minimum-width pills and the gaps between them.
    let viewportWidth: CGFloat
    /// A minimum-width pill plus one gap: the distance between two resting positions.
    let step: CGFloat
    /// In overflow, whether a second overflow button fits before the viewport without hiding one more pill (brief 43
    /// Peer 5 item 9). The viewport keeps the room of one button (step 42); the space left after its whole pills is
    /// less than a pill, and when it is at least a button the leading button gets a slot of its own, kept even while
    /// nothing is hidden on the left so the pills do not move as the strip scrolls. Otherwise one button after the
    /// viewport stands for both sides.
    let reservesLeadingButton: Bool

    /// - Parameters:
    ///   - available: the width for the pills plus the buttons (the header minus its insets).
    ///   - count: the number of pills.
    ///   - buttonsWidth: the room the header buttons take after the pills, each with its gap.
    ///   - overflowButtonWidth: the room the overflow button takes, with its gap (only in overflow).
    ///   - spacing: the gap between two pills.
    init(
        available: CGFloat,
        count: Int,
        minimumTabWidth: CGFloat,
        maximumTabWidth: CGFloat,
        buttonsWidth: CGFloat,
        overflowButtonWidth: CGFloat,
        spacing: CGFloat
    ) {
        layout = TerminalTabStripLayout(
            available: available,
            count: count,
            minimumTabWidth: minimumTabWidth,
            maximumTabWidth: maximumTabWidth,
            newTabWidth: buttonsWidth,
            spacing: spacing
        )
        self.count = max(0, count)
        step = minimumTabWidth + spacing
        guard layout.tabsOverflow, step > 0 else {
            visibleCount = self.count
            viewportWidth = 0
            reservesLeadingButton = false
            return
        }
        let room = available - buttonsWidth - overflowButtonWidth
        let fitting = Int(((room + spacing) / step).rounded(.down))
        visibleCount = min(self.count, max(0, fitting))
        viewportWidth = visibleCount > 0 ? CGFloat(visibleCount) * step - spacing : 0
        reservesLeadingButton = visibleCount > 0 && room - viewportWidth >= overflowButtonWidth
    }

    /// The overflow buttons at a resting position: `before` the viewport (only with `reservesLeadingButton`) lists the
    /// pills hidden on the left, `after` it the pills hidden on the right, or, without a leading slot, those of both
    /// sides. `nil` where nothing is hidden.
    func overflowButtons(firstIndex: Int) -> (before: TerminalTabOverflowButton?, after: TerminalTabOverflowButton?) {
        let visible = visibleRange(firstIndex: firstIndex)
        let hidden = hiddenIndices(firstIndex: firstIndex)
        let leading = hidden.filter { $0 < visible.lowerBound }
        let trailing = hidden.filter { $0 >= visible.upperBound }
        guard reservesLeadingButton else {
            return (nil, TerminalTabOverflowButton(leading: leading, trailing: trailing))
        }
        return (
            TerminalTabOverflowButton(leading: leading, trailing: []),
            TerminalTabOverflowButton(leading: [], trailing: trailing)
        )
    }

    /// `true` when the pills scroll.
    var tabsOverflow: Bool {
        layout.tabsOverflow
    }

    /// The last resting position: the last pill at the viewport's trailing edge.
    var maximumFirstIndex: Int {
        max(0, count - visibleCount)
    }

    /// `firstIndex` kept within `0 ... maximumFirstIndex`.
    func clamped(firstIndex: Int) -> Int {
        min(max(0, firstIndex), maximumFirstIndex)
    }

    /// The content offset of a resting position.
    func offset(firstIndex: Int) -> CGFloat {
        CGFloat(clamped(firstIndex: firstIndex)) * step
    }

    /// The resting position nearest to a content offset (where a scroll comes to rest).
    func restingFirstIndex(offset: CGFloat) -> Int {
        guard step > 0 else {
            return 0
        }
        return clamped(firstIndex: Int((offset / step).rounded()))
    }

    /// The resting position the strip shows: `scrolled` (the pill at the leading edge as last scrolled) kept within
    /// range, or, before anything has scrolled, the position nearest the start that reveals `selected`. The strip's
    /// scroll position, fades and overflow buttons all read it, so the first layout already shows the selected pill
    /// and the right counts (brief 43 Peer 7: no scroll after a later run-loop turn).
    func shownFirstIndex(scrolled: Int?, selected: Int?) -> Int {
        if let scrolled {
            return clamped(firstIndex: scrolled)
        }
        return firstIndex(revealing: selected ?? 0, from: 0)
    }

    /// A resting position as the scroll view's anchor along the pills' row (0: the first pill at the leading edge,
    /// 1: the last pill at the trailing edge): the strip's initial scroll position (`defaultScrollAnchor`), which
    /// SwiftUI applies in the first layout pass.
    func anchorX(firstIndex: Int) -> CGFloat {
        // In overflow every pill is `layout.tabMaximumWidth` (the minimum) wide, `step` apart.
        let rowWidth = CGFloat(count - 1) * step + layout.tabMaximumWidth
        let scrollable = rowWidth - viewportWidth
        guard tabsOverflow, scrollable > 0 else {
            return 0
        }
        return min(1, offset(firstIndex: firstIndex) / scrollable)
    }

    /// The pills shown at a resting position.
    func visibleRange(firstIndex: Int) -> Range<Int> {
        let first = clamped(firstIndex: firstIndex)
        return first ..< min(count, first + visibleCount)
    }

    /// The pills hidden at a resting position (outside the viewport), in strip order: the overflow menu's items.
    func hiddenIndices(firstIndex: Int) -> [Int] {
        guard tabsOverflow else {
            return []
        }
        let visible = visibleRange(firstIndex: firstIndex)
        return (0 ..< count).filter { !visible.contains($0) }
    }

    /// The items of `tabs` (the strip's tabs, in order) hidden at a resting position: the overflow menu's items.
    func hiddenTabs<Tab>(_ tabs: [Tab], firstIndex: Int) -> [Tab] {
        hiddenIndices(firstIndex: firstIndex).compactMap { tabs.indices.contains($0) ? tabs[$0] : nil }
    }

    /// `true` when the overflow button shows: at least one pill is hidden.
    func showsOverflowButton(firstIndex: Int) -> Bool {
        !hiddenIndices(firstIndex: firstIndex).isEmpty
    }

    /// The resting position that shows `selected` with the least scrolling from `current` (unchanged when it shows
    /// clear of the fades). Among the positions that show it, one where it is clear of both fading edges wins; when
    /// none is (one or two visible pills), the nearest that shows it.
    func firstIndex(revealing selected: Int, from current: Int) -> Int {
        let first = clamped(firstIndex: current)
        guard visibleCount > 0, (0 ..< count).contains(selected) else {
            return first
        }
        let showing = (0 ... maximumFirstIndex).filter { visibleRange(firstIndex: $0).contains(selected) }
        let clear = showing.filter { !atHiddenLeadingEdge(selected, firstIndex: $0)
            && !atHiddenTrailingEdge(selected, firstIndex: $0)
        }
        let candidates = clear.isEmpty ? showing : clear
        return candidates.min { abs($0 - first) < abs($1 - first) } ?? first
    }

    /// Whether pills are hidden before the leading edge at a resting position.
    func hidesLeadingEdge(firstIndex: Int) -> Bool {
        tabsOverflow && clamped(firstIndex: firstIndex) > 0
    }

    /// Whether pills are hidden past the trailing edge at a resting position.
    func hidesTrailingEdge(firstIndex: Int) -> Bool {
        tabsOverflow && clamped(firstIndex: firstIndex) + visibleCount < count
    }

    /// Whether a content `offset` is a resting position: there every shown pill is whole, so neither edge fades (a fade
    /// over a whole, outlined pill read as a cut pill, UX2-02 review); the fades show only while the strip scrolls
    /// between two resting positions. `nil` (no offset reported yet) is the first layout's resting position.
    func isResting(offset: CGFloat?) -> Bool {
        guard let offset else {
            return true
        }
        return abs(offset - self.offset(firstIndex: restingFirstIndex(offset: offset))) < Layout.measureTolerance
    }

    /// Whether the leading edge fades: pills are hidden before it and its pill is not the selected one.
    func fadesLeadingEdge(firstIndex: Int, selected: Int?) -> Bool {
        hidesLeadingEdge(firstIndex: firstIndex) && !isLeadingPill(selected, firstIndex: firstIndex)
    }

    /// Whether the trailing edge fades: pills are hidden past it and its pill is not the selected one.
    func fadesTrailingEdge(firstIndex: Int, selected: Int?) -> Bool {
        hidesTrailingEdge(firstIndex: firstIndex) && !isTrailingPill(selected, firstIndex: firstIndex)
    }

    /// `true` when `selected` sits at an edge past which pills are hidden (it would be under that edge's fade).
    private func atHiddenLeadingEdge(_ selected: Int, firstIndex: Int) -> Bool {
        hidesLeadingEdge(firstIndex: firstIndex) && isLeadingPill(selected, firstIndex: firstIndex)
    }

    private func atHiddenTrailingEdge(_ selected: Int, firstIndex: Int) -> Bool {
        hidesTrailingEdge(firstIndex: firstIndex) && isTrailingPill(selected, firstIndex: firstIndex)
    }

    private func isLeadingPill(_ index: Int?, firstIndex: Int) -> Bool {
        visibleCount > 0 && index == clamped(firstIndex: firstIndex)
    }

    private func isTrailingPill(_ index: Int?, firstIndex: Int) -> Bool {
        visibleCount > 0 && index == visibleRange(firstIndex: firstIndex).upperBound - 1
    }
}
