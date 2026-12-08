import AppKit
import CoreKit
@testable import Kite
import Testing

/// Who drags a row of the Files tree: the list's own table. With `onDrag` the row's cell view started the drag and the
/// table tracked the same press for its drag selection; the drag took the mouse-up, so after a vertical row drag the
/// table went on selecting: the highlight stayed and the next row drag did not start (`FileTreeDragItem`).
@MainActor
@Suite(.serialized)
struct FileTreeRowDragHostedTests {
    @Test func theTableItselfDragsEachRowAsItsFile() async throws {
        var options = BranchSnapshotWindow.Options()
        options.sidebarTab = .files
        let shot = try #require(await BranchSnapshotWindow(options))
        shot.window.orderFront(nil)
        try await Task.sleep(for: SnapshotRenderer.settleTime)
        let outline = try #require(FirstClickProbe.view(of: NSOutlineView.self, under: shot.window.contentView))
        let rows = shot.workspace.tree.rows
        try #require(rows.count > 1)
        for (index, row) in rows.enumerated() {
            let item = try #require(outline.item(atRow: index))
            let writer = outline.dataSource?.outlineView?(outline, pasteboardWriterForItem: item)
            let types = writer?.writableTypes(for: NSPasteboard(name: .drag)) ?? []
            #expect(types.contains(.fileURL), "row \(row.node.name): \(types.map(\.rawValue))")
        }
        let inKite = outline.draggingSession(NSDraggingSession(), sourceOperationMaskFor: .withinApplication)
        #expect(inKite == .copy, "a terminal takes a row as a copy")
        let outside = outline.draggingSession(NSDraggingSession(), sourceOperationMaskFor: .outsideApplication)
        #expect(outside == .copy, "Finder and other apps copy a row's file, never move it (is: \(outside.rawValue))")
        await shot.close()
    }
}
