import SwiftUI

/// The editor band's chips in their scroll view (`EditorTabBarView`). While they fit, the scroll view hugs them. Once
/// they overflow (EDSTRIP, crossmode b6: after a relaunch the strip rested with a cut chip at its leading edge), the
/// viewport is as wide as the most whole chips that fit before "»" (`EditorTabStripScroll`), scrolling rests on chip
/// boundaries (view-aligned), and the first layout already rests on the position that shows the active chip; a later
/// change of the active chip, the room or the tabs scrolls the least that shows it whole.
extension EditorTabBarView {
    func scroller(_ layout: TerminalTabStripLayout, scroll: EditorTabStripScroll?, available: CGFloat) -> some View {
        ScrollViewReader { scroller in
            ScrollView(.horizontal, showsIndicators: false) {
                scrolledRow(layout, available: available)
            }
            .coordinateSpace(.named(Self.viewportSpace))
            .scrollDisabled(!layout.tabsOverflow)
            .scrollTargetBehavior(.viewAligned)
            // The first layout pass already rests on the active chip (a relaunch): a `scrollTo` made later lands only
            // in a later pass. After that the default anchor again.
            .defaultScrollAnchor(initialAnchor(scroll))
            // Without overflow the scroll view hugs its tabs, leaving the rest of the band to the drag strip.
            .fixedSize(horizontal: !layout.tabsOverflow, vertical: false)
            .frame(width: scroll?.viewportWidth)
            .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { viewportWidth = $0 }
            // The active chip is scrolled into view when it changes, and again when the strip starts to overflow or
            // its room or tabs change (audit 0.1.10 D2: tabs moved in at once overflowed with the active one hidden),
            // after the pass that lays the chips out.
            .onChange(of: EditorTabStripReveal(
                active: paneActiveTabID, layout: layout, count: paneTabs.count, available: available
            ), initial: true) { _, _ in
                guard let scroll else {
                    return
                }
                Task { @MainActor in
                    reveal(in: scroll, scroller: scroller)
                }
            }
            .onDisappear { scrollOffset = nil }
            .onHover { hoverChanged($0) }
        }
    }

    /// The chips inside the scroll view, reporting how far the strip is scrolled.
    private func scrolledRow(_ layout: TerminalTabStripLayout, available: CGFloat) -> some View {
        tabRow(
            minimum: layout.tabMinimumWidth,
            maxWidth: layout.tabMaximumWidth,
            frozen: layout.tabsOverflow ? nil : frozenWidths(room: available)
        )
        .scrollTargetLayout()
        .onGeometryChange(for: CGFloat.self) { proxy in
            -proxy.frame(in: .scrollView).minX
        } action: { offset in
            scrollOffset = offset
        }
    }

    /// Freezes the chip widths while the pointer is over the strip; a release re-flows smoothly, once.
    private func hoverChanged(_ inside: Bool) {
        withAnimation(Motion.chipMove(reduceMotion: reduceMotion)) {
            if inside {
                widthFreeze.pointerEntered(order: paneTabs.map(\.id))
            } else {
                widthFreeze.pointerExited()
            }
        }
    }

    /// The scroll view's anchor in the first layout pass: the resting position that shows the active chip.
    private func initialAnchor(_ scroll: EditorTabStripScroll?) -> UnitPoint? {
        guard let scroll, scrollOffset == nil else {
            return nil
        }
        let first = scroll.firstIndex(revealing: activeIndex, from: 0)
        return UnitPoint(x: scroll.anchorX(firstIndex: first), y: 0)
    }

    /// Scrolls the least that shows the active chip whole, resting with a whole chip at the leading edge (also when
    /// the strip was left between two resting positions, by a change of its room). Not animated: an animated scroll
    /// advances only with display frames (brief 43 Peer 11).
    private func reveal(in scroll: EditorTabStripScroll, scroller: ScrollViewProxy) {
        let current = scroll.restingFirstIndex(offset: scrollOffset)
        let target = scroll.firstIndex(revealing: activeIndex, from: current)
        guard target != current || !scroll.isResting(offset: scrollOffset), paneTabs.indices.contains(target) else {
            return
        }
        var transaction = Transaction()
        transaction.disablesAnimations = true // Also when the selection itself was made inside an animation.
        withTransaction(transaction) {
            scroller.scrollTo(paneTabs[target].id, anchor: .leading)
        }
        scrollOffset = scroll.offset(firstIndex: target) // Where the strip now rests, before the row reports it.
    }

    /// The active chip's place in this pane's strip.
    private var activeIndex: Int? {
        paneActiveTabID.flatMap { id in paneTabs.firstIndex { $0.id == id } }
    }
}
