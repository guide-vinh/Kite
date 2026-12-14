import SwiftUI

/// A strip chip as a drag source (DRAGTABS): an AppKit drag session of `item` (`WindowMoveBlocker` with `drag`,
/// `ChipDragSource`; SwiftUI's `.onDrag` never started in the title-bar row), and the chip reports its frame in
/// the strip's coordinate space (`TabStripDropZone`) for the drop's slot. A frame is not removed when the chip goes:
/// the panel swaps its header (empty state / tabs) and the old one's disappearance came after the new one's report;
/// only the strip's current chips are read (`TabStripDragState.chipFrames(_:in:)`). Off without a handler; while
/// `isEnabled` is `false` (a chip showing its rename field keeps its own text drags) the chip starts no drag. The
/// chip's area is out of the window's title-bar drag region, so in the title-bar row a drag on it is the chip's, not a
/// window move.
struct TabStripChipDrag: ViewModifier {
    let strip: TabStripDragState.Strip
    let id: UUID
    let item: TabStripDragState.Item
    let handler: TabStripDragHandler?
    var isEnabled = true

    /// `isEnabled` never changes the chip's structure, only the blocker's drag source: a branch on it gave the chip a
    /// new identity as its rename field opened, and while the old chip faded out with the selection's animation both
    /// showed a rename field; the second took the keyboard from the first, which committed and closed both (t05 T25,
    /// runs 48553781410 and 48562011524).
    func body(content: Content) -> some View {
        if let handler {
            content
                .onGeometryChange(for: CGRect.self) { proxy in
                    proxy.frame(in: .named(strip))
                } action: { frame in
                    handler.state.setChipFrame(frame, of: id, in: strip)
                }
                // The drag source (AppKit: `.onDrag` never started in the title-bar row), out of the drag region.
                .background(WindowMoveBlocker(drag: isEnabled ? (item, strip, handler) : nil))
        } else {
            content
        }
    }
}

extension View {
    /// Makes this chip a drag source of `item` in `strip` (`TabStripChipDrag`).
    func tabStripChip(
        _ strip: TabStripDragState.Strip, id: UUID, item: TabStripDragState.Item, handler: TabStripDragHandler?,
        isEnabled: Bool = true
    ) -> some View {
        modifier(TabStripChipDrag(strip: strip, id: id, item: item, handler: handler, isEnabled: isEnabled))
    }
}
