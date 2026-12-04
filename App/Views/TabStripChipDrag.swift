import SwiftUI

/// A strip chip as a drag source (DRAGTABS): `.onDrag` starts a tab drag of `item`, and the chip reports its frame in
/// the strip's coordinate space (`TabStripDropZone`) for the drop's slot. A frame is not removed when the chip goes:
/// the panel swaps its header (empty state / tabs) and the old one's disappearance came after the new one's report;
/// only the strip's current chips are read (`TabStripDragState.chipFrames(_:in:)`). Off without a handler, and while
/// `isEnabled` is `false` (a chip showing its rename field keeps its own text drags). The chip's area is out of
/// the window's title-bar drag region (`WindowMoveBlocker`), so in the title-bar row a drag reaches `.onDrag`.
struct TabStripChipDrag: ViewModifier {
    let strip: TabStripDragState.Strip
    let id: UUID
    let item: TabStripDragState.Item
    let handler: TabStripDragHandler?
    var isEnabled = true

    func body(content: Content) -> some View {
        if let handler, isEnabled {
            content
                .onDrag {
                    handler.begin(item)
                    return TabStripDragItem.provider(for: item)
                }
                .onGeometryChange(for: CGRect.self) { proxy in
                    proxy.frame(in: .named(strip))
                } action: { frame in
                    handler.state.setChipFrame(frame, of: id, in: strip)
                }
                // The editor band is the window's title-bar row: without this a drag there moves the window.
                .background(WindowMoveBlocker())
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
