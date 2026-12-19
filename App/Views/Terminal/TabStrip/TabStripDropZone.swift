import SwiftUI

/// A tab strip as a drop target (DRAGTABS): its coordinate space (the chips report their frames in it,
/// `TabStripChipDrag`), the drop (`TabStripDropDelegate`) and the insertion line at the hovered slot. Without a handler
/// the strip takes no drops.
struct TabStripDropZone: ViewModifier {
    let strip: TabStripDragState.Strip
    let handler: TabStripDragHandler?
    /// The strip's chip ids, in strip order.
    let order: [UUID]
    /// The gap between two chips (the line sits in its middle).
    let spacing: CGFloat
    /// Where the line sits in a strip without chips.
    let leadingX: CGFloat
    /// The line's height (the chips').
    let lineHeight: CGFloat
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func body(content: Content) -> some View {
        if let handler {
            content
                .coordinateSpace(.named(strip))
                .overlay(alignment: .leading) {
                    line(handler.state)
                }
                .onDrop(
                    of: [TabStripDragItem.type],
                    delegate: TabStripDropDelegate(
                        strip: strip, handler: handler, order: order, reduceMotion: reduceMotion
                    )
                )
        } else {
            content
        }
    }

    @ViewBuilder private func line(_ state: TabStripDragState) -> some View {
        if let target = state.target, target.strip == strip,
           let centre = TabStripDropTarget.lineX(
               forSlot: target.slot, chipFrames: state.chipFrames(order, in: strip), spacing: spacing,
               leadingX: leadingX
           )
        {
            TabStripInsertionLine(height: lineHeight)
                .offset(x: centre - Layout.tabStripInsertionLineWidth / 2)
                .allowsHitTesting(false)
        }
    }
}

extension View {
    /// Makes this strip a drop target of tab drags (`TabStripDropZone`).
    func tabStripDropZone(
        _ strip: TabStripDragState.Strip, handler: TabStripDragHandler?, order: [UUID], spacing: CGFloat,
        leadingX: CGFloat, lineHeight: CGFloat
    ) -> some View {
        modifier(TabStripDropZone(
            strip: strip, handler: handler, order: order, spacing: spacing, leadingX: leadingX, lineHeight: lineHeight
        ))
    }
}
