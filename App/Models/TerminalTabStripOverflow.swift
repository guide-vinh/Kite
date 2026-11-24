import CoreGraphics

// The terminal strip's geometry, including the overflow mode (brief 42 Peer 6): no pill is ever drawn cut at rest.
// Pills fit their titles (step 50 W5): each is its natural width within a floor and a maximum. While the pills fit
// (`TerminalTabStripLayout`), they sit inline and the long titles shrink, truncated, before anything scrolls. Once the
// pills, each at most the overflow width (`minimumTabWidth`), no longer fit next to the header buttons, they scroll
// at that width (a short title keeps its own) in a viewport of whole pills (`TerminalPillRow`), and scrolling rests on
// pill boundaries, so every visible pill is whole. The header's buttons then take their compact room (the agent
// chevron hides). An edge past which pills are hidden shows a fade while the strip scrolls, and the overflow button
// (`TerminalTabOverflowMenu`, fix round 1) lists the hidden pills; its width comes out of the viewport. The selected
// pill never sits under a fade: `firstIndex(revealing:from:)` prefers a resting position that keeps it clear of both
// edges, and an edge whose pill is the selected one does not fade (with one or two visible pills there may be no such
// position; the overflow button is then the sign). Positions are counted in pills: `firstIndex` is the pill at the
// viewport's leading edge at rest.

struct TerminalTabStripOverflow: Equatable {
    /// The inline/overflow decision and the pills' widest width (the same rule as the editor band's).
    let layout: TerminalTabStripLayout
    /// The number of pills.
    let count: Int
    /// The overflowing pills (empty while they fit inline).
    let row: TerminalPillRow
    /// In overflow, whether a second overflow button fits before the viewport without hiding one more pill (brief 43
    /// Peer 5 item 9). The viewport keeps the room of one button (step 42); the space left after its whole pills is
    /// less than a pill, and when it is at least a button the leading button gets a slot of its own, kept even while
    /// nothing is hidden on the left so the pills do not move as the strip scrolls. Otherwise one button after the
    /// viewport stands for both sides.
    let reservesLeadingButton: Bool

    /// Every pill at least `maximumTabWidth` wide (titles not known): the step 42 geometry, every scrolling pill at
    /// `minimumTabWidth`.
    /// - Parameters:
    ///   - available: the width for the pills plus the buttons (the header minus its insets).
    ///   - count: the number of pills.
    ///   - buttonsWidth: the room the header buttons take after the inline pills, each with its gap.
    ///   - compactButtonsWidth: their room while the pills scroll (the agent chevron hidden); `nil`: `buttonsWidth`.
    ///   - overflowButtonWidth: the room the overflow button takes, with its gap (only in overflow).
    ///   - spacing: the gap between two pills.
    init(
        available: CGFloat,
        count: Int,
        minimumTabWidth: CGFloat,
        maximumTabWidth: CGFloat,
        buttonsWidth: CGFloat,
        compactButtonsWidth: CGFloat? = nil,
        overflowButtonWidth: CGFloat,
        spacing: CGFloat
    ) {
        self.init(
            available: available,
            naturalWidths: Array(repeating: maximumTabWidth, count: max(0, count)),
            floor: minimumTabWidth,
            minimumTabWidth: minimumTabWidth,
            maximumTabWidth: maximumTabWidth,
            buttonsWidth: buttonsWidth,
            compactButtonsWidth: compactButtonsWidth,
            overflowButtonWidth: overflowButtonWidth,
            spacing: spacing
        )
    }

    /// Pills fitted to their titles (step 50 W5): `naturalWidths` holds each pill's natural width in strip order
    /// (`TerminalPillMeasure`); every pill is at least `floor` wide.
    init(
        available: CGFloat,
        naturalWidths: [CGFloat],
        floor: CGFloat,
        minimumTabWidth: CGFloat,
        maximumTabWidth: CGFloat,
        buttonsWidth: CGFloat,
        compactButtonsWidth: CGFloat? = nil,
        overflowButtonWidth: CGFloat,
        spacing: CGFloat
    ) {
        layout = TerminalTabStripLayout(
            available: available,
            naturalWidths: naturalWidths,
            floor: floor,
            minimumTabWidth: minimumTabWidth,
            maximumTabWidth: maximumTabWidth,
            newTabWidth: buttonsWidth,
            spacing: spacing
        )
        count = naturalWidths.count
        guard layout.tabsOverflow else {
            row = TerminalPillRow(widths: [], spacing: spacing, room: 0)
            reservesLeadingButton = false
            return
        }
        let room = available - (compactButtonsWidth ?? buttonsWidth) - overflowButtonWidth
        row = TerminalPillRow(widths: naturalWidths.map(layout.width(ofNatural:)), spacing: spacing, room: room)
        reservesLeadingButton = row.visibleCount > 0 && room - row.viewportWidth >= overflowButtonWidth
    }

    /// The pills the strip shows whole: all of them while they fit; in overflow the most whole pills a resting
    /// position shows before the buttons (0 when not even one fits: then no pill shows rather than a cut one).
    var visibleCount: Int {
        tabsOverflow ? row.visibleCount : count
    }

    /// The scroll viewport's width in overflow: the widest run of whole pills (and the gaps between them).
    var viewportWidth: CGFloat {
        row.viewportWidth
    }

    /// The width of the pill whose natural width is `natural`, inline or scrolling.
    func width(ofNatural natural: CGFloat) -> CGFloat {
        layout.width(ofNatural: natural)
    }

    /// Where pill `index` starts in the scrolled row (overflow only).
    func pillStart(_ index: Int) -> CGFloat {
        row.starts.indices.contains(index) ? row.starts[index] : 0
    }

    /// The width of pill `index` in the scrolled row (overflow only).
    func pillWidth(_ index: Int) -> CGFloat {
        row.widths.indices.contains(index) ? row.widths[index] : 0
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

    /// The last resting position: the first one that shows the last pill whole.
    var maximumFirstIndex: Int {
        tabsOverflow ? row.maximumFirstIndex : 0
    }

    /// `firstIndex` kept within `0 ... maximumFirstIndex`.
    func clamped(firstIndex: Int) -> Int {
        min(max(0, firstIndex), maximumFirstIndex)
    }

    /// The content offset of a resting position.
    func offset(firstIndex: Int) -> CGFloat {
        tabsOverflow ? row.offset(firstIndex: firstIndex) : 0
    }

    /// The resting position nearest to a content offset (where a scroll comes to rest).
    func restingFirstIndex(offset: CGFloat) -> Int {
        tabsOverflow ? row.restingFirstIndex(offset: offset) : 0
    }

    /// The width the whole pills shown at a resting position take; the viewport's room after them is masked at rest.
    func shownWidth(firstIndex: Int) -> CGFloat {
        row.shownWidth(firstIndex: firstIndex)
    }

    /// The room the scrolled content keeps after the last pill (`TerminalPillRow.trailingPadding`).
    var trailingPadding: CGFloat {
        row.trailingPadding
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
        let scrollable = row.contentWidth - viewportWidth
        guard tabsOverflow, scrollable > 0 else {
            return 0
        }
        return min(1, offset(firstIndex: firstIndex) / scrollable)
    }

    /// The pills shown at a resting position.
    func visibleRange(firstIndex: Int) -> Range<Int> {
        tabsOverflow ? row.visibleRange(firstIndex: firstIndex) : 0 ..< count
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
        tabsOverflow && visibleRange(firstIndex: firstIndex).upperBound < count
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
