import AppKit

/// The file tree's drop area (FR-TREE-24), an AppKit view behind the list: it takes file drags for the whole area, asks
/// the list's table which row is under the pointer, and scrolls the list while the drag rests near its top or bottom
/// edge. Clicks never reach it. (SwiftUI's drop modifiers report a place, but neither the row nor the drag's source.)
final class TreeDropView: NSView {
    var drops: FileTreeDropViewModel?
    /// How many rows the tree has; while the table shows another number it is being updated and no row is certain.
    var rowCount: @MainActor () -> Int = { 0 }
    /// Files that were dropped and wait for the end of their drag (`startPendingDrop`).
    private var pending: (items: [URL], folder: URL)?
    private var settling: Task<Void, Never>?

    override init(frame: NSRect) {
        super.init(frame: frame)
        registerForDraggedTypes([.fileURL])
    }

    @available(*, unavailable)
    required init?(coder _: NSCoder) {
        nil
    }

    override func hitTest(_: NSPoint) -> NSView? {
        nil
    }

    override func layout() {
        super.layout()
        offerRowsAsCopies()
    }

    /// The list's table drags its rows (`FileTreeDragItem`) and offers them inside the app as a move only, which a
    /// terminal, asking for a copy, could not take. Nothing in Kite moves a dragged row.
    func offerRowsAsCopies() {
        table(at: convert(NSPoint(x: bounds.midX, y: bounds.midY), to: nil))?
            .setDraggingSourceOperationMask(.copy, forLocal: true)
    }

    // MARK: NSDraggingDestination

    override func draggingEntered(_ sender: any NSDraggingInfo) -> NSDragOperation {
        draggingUpdated(sender)
    }

    override func draggingUpdated(_ sender: any NSDraggingInfo) -> NSDragOperation {
        guard let drops, Self.accepts(sender) else { return [] }
        let table = table(at: sender.draggingLocation)
        if let table {
            scrollNearEdge(table, at: sender.draggingLocation)
        }
        guard table == nil || table?.numberOfRows == rowCount() else {
            return drops.target == nil ? [] : .copy // Rows are being updated: the last target stands.
        }
        drops.hover(overRow: table.flatMap { Self.row(in: $0, at: sender.draggingLocation) })
        return .copy
    }

    override func draggingExited(_: (any NSDraggingInfo)?) {
        drops?.endHover()
    }

    override func draggingEnded(_: any NSDraggingInfo) {
        drops?.endHover()
        startPendingDrop()
    }

    /// The files go where the highlight was. They are read here and copied once the drag is over.
    override func performDragOperation(_ sender: any NSDraggingInfo) -> Bool {
        let items = Self.fileURLs(in: sender.draggingPasteboard)
        guard let drops, let folder = drops.target?.folder, Self.accepts(sender), !items.isEmpty else { return false }
        drops.endHover()
        pending = (items, folder)
        return true
    }

    override func concludeDragOperation(_: (any NSDraggingInfo)?) {
        settling = Task { [weak self] in
            do {
                try await Task.sleep(for: Timing.treeDropSettle)
            } catch {
                return // The end of the drag came first.
            }
            self?.startPendingDrop()
        }
    }

    /// Copies the dropped files: at the end of the drag, or `Timing.treeDropSettle` after the drop when no end is
    /// reported. Not earlier: a copy takes milliseconds, so its editor tab opened while AppKit was still finishing the
    /// drag, and Kite sometimes died with a corrupted heap (ADR 2026-12-08 files-dropped-on-the-tree-are-copied).
    private func startPendingDrop() {
        settling?.cancel()
        settling = nil
        guard let (items, folder) = pending else { return }
        pending = nil
        drops?.drop(items, into: folder)
    }

    // MARK: Private

    /// Files from another app that may be copied. A drag that started in Kite (a tree row on its way to a terminal) is
    /// not taken: the tree does not move its own items.
    private static func accepts(_ info: any NSDraggingInfo) -> Bool {
        info.draggingSource == nil && info.draggingSourceOperationMask.contains(.copy)
            && info.draggingPasteboard.availableType(from: [.fileURL]) != nil
    }

    private static func fileURLs(in pasteboard: NSPasteboard) -> [URL] {
        let options: [NSPasteboard.ReadingOptionKey: Any] = [.urlReadingFileURLsOnly: true]
        let urls = pasteboard.readObjects(forClasses: [NSURL.self], options: options) as? [URL] ?? []
        return urls.map { ($0 as NSURL).filePathURL ?? $0 } // Finder may hand over file reference URLs.
    }

    private static func row(in table: NSTableView, at location: NSPoint) -> Int? {
        let row = table.row(at: table.convert(location, from: nil))
        return row >= 0 ? row : nil
    }

    /// The list's table when it is under `location` (window coordinates); `nil` over the empty state.
    private func table(at location: NSPoint) -> NSTableView? {
        var ancestor = superview
        while let view = ancestor {
            if let table = Self.table(under: view, at: location) {
                return table
            }
            ancestor = view.superview
        }
        return nil
    }

    private static func table(under view: NSView, at location: NSPoint) -> NSTableView? {
        if let table = view as? NSTableView {
            guard let scroll = table.enclosingScrollView, !table.isHiddenOrHasHiddenAncestor,
                  scroll.bounds.contains(scroll.convert(location, from: nil)) else { return nil }
            return table
        }
        for subview in view.subviews {
            if let table = table(under: subview, at: location) {
                return table
            }
        }
        return nil
    }

    private func scrollNearEdge(_ table: NSTableView, at location: NSPoint) {
        guard let scroll = table.enclosingScrollView else { return }
        let area = convert(bounds, to: nil) // Window coordinates: y grows upwards.
        let clip = scroll.contentView
        var visible = clip.bounds
        if area.maxY - location.y < Layout.treeDropScrollZone {
            visible.origin.y -= Layout.treeDropScrollStep
        } else if location.y - area.minY < Layout.treeDropScrollZone {
            visible.origin.y += Layout.treeDropScrollStep
        } else {
            return
        }
        clip.scroll(to: clip.constrainBoundsRect(visible).origin)
        scroll.reflectScrolledClipView(clip)
    }
}
