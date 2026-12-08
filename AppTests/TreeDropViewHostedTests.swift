import AppKit
import CoreKit
@testable import Kite
import Testing

/// The drop area behind the file tree in the real project window: the row under the pointer decides the target, a drag
/// that started in Kite or may not copy is refused, and clicks still reach the rows (`FirstClickChromeHostedTests`).
@MainActor
@Suite(.serialized)
struct TreeDropViewHostedTests {
    private let file = URL(filePath: "/elsewhere/a.txt")

    private struct Parts {
        let shot: BranchSnapshotWindow
        let area: TreeDropView
        let outline: NSOutlineView

        @MainActor var drops: FileTreeDropViewModel {
            shot.workspace.actions.drops
        }
    }

    private func parts() async throws -> Parts {
        var options = BranchSnapshotWindow.Options()
        options.sidebarTab = .files
        let shot = try #require(await BranchSnapshotWindow(options))
        shot.window.orderFront(nil)
        try await Task.sleep(for: SnapshotRenderer.settleTime)
        return try Parts(
            shot: shot,
            area: #require(FirstClickProbe.view(of: TreeDropView.self, under: shot.window.contentView)),
            outline: #require(FirstClickProbe.view(of: NSOutlineView.self, under: shot.window.contentView))
        )
    }

    @Test func eachRowIsATargetAndTheEmptyAreaIsTheProject() async throws {
        let parts = try await parts()
        let (tree, root) = (parts.shot.workspace.tree, parts.drops.root)
        #expect(parts.outline.numberOfRows == tree.rows.count)
        for index in tree.rows.indices {
            let drag = FakeFileDrag([file], at: FirstClickProbe.centre(ofRow: index, in: parts.outline))
            defer { drag.release() }
            #expect(parts.area.draggingUpdated(drag) == .copy)
            #expect(parts.drops.target == TreeDropTarget.at(index, in: tree.rows, root: root), "row \(index)")
        }
        let area = parts.area.convert(parts.area.bounds, to: nil)
        let last = parts.outline.convert(parts.outline.rect(ofRow: tree.rows.count - 1), to: nil)
        try #require(last.minY - area.minY > 2 * Layout.treeDropScrollZone, "room under the last row")
        let drag = FakeFileDrag([file], at: NSPoint(x: area.midX, y: (last.minY + area.minY) / 2))
        defer { drag.release() }
        #expect(parts.area.draggingUpdated(drag) == .copy)
        #expect(parts.drops.target == TreeDropTarget(folder: root, collapsed: nil))
        parts.area.draggingExited(drag)
        #expect(parts.drops.target == nil)
        await parts.shot.close()
    }

    @Test func aDragFromKiteOrWithoutCopyIsRefused() async throws {
        let parts = try await parts()
        let point = FirstClickProbe.centre(ofRow: 0, in: parts.outline)
        let own = FakeFileDrag([file], at: point, source: NSObject())
        let moveOnly = FakeFileDrag([file], at: point, operations: .move)
        let web = try FakeFileDrag([#require(URL(string: "https://example.com/a"))], at: point)
        for drag in [own, moveOnly, web] {
            #expect(parts.area.draggingEntered(drag) == [])
            #expect(!parts.area.performDragOperation(drag))
            #expect(parts.drops.target == nil)
            drag.release()
        }
        await parts.shot.close()
    }
}
