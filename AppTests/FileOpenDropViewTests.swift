import AppKit
@testable import Kite
import Testing

/// The drop area that opens files (FR-PRJ-15), its drag-destination methods called directly: nothing is dragged.
@MainActor
@Suite(.serialized)
struct FileOpenDropViewTests {
    private final class Record {
        var hovers: [Bool] = []
        var drops: [[URL]] = []
    }

    private let files = [URL(filePath: "/elsewhere/a.txt"), URL(filePath: "/elsewhere/b.txt")]

    private func area(_ record: Record) -> FileOpenDropView {
        let view = FileOpenDropView(frame: NSRect(x: 0, y: 0, width: 100, height: 100))
        view.onHover = { record.hovers.append($0) }
        view.onDrop = { record.drops.append($0) }
        return view
    }

    /// From another app, and from the Files tree (a source in Kite that offers a copy).
    @Test(arguments: [false, true])
    func droppedFilesAreHandedOverOnceTheDragIsOver(fromKite: Bool) {
        let record = Record()
        let view = area(record)
        let drag = FakeFileDrag(files, at: .zero, source: fromKite ? NSObject() : nil, operations: .copy)
        defer { drag.release() }
        #expect(view.draggingEntered(drag) == .copy)
        #expect(view.draggingUpdated(drag) == .copy)
        #expect(record.hovers == [true])
        #expect(view.performDragOperation(drag))
        view.concludeDragOperation(drag)
        #expect(record.drops.isEmpty, "not while AppKit finishes the drag")
        view.draggingEnded(drag)
        #expect(record.drops == [files])
        #expect(record.hovers == [true, false])
        view.draggingEnded(drag)
        #expect(record.drops.count == 1)
    }

    @Test func withoutAReportedEndTheFilesAreHandedOverAfterTheSettleTime() async throws {
        let record = Record()
        let view = area(record)
        let drag = FakeFileDrag(files, at: .zero)
        defer { drag.release() }
        #expect(view.performDragOperation(drag))
        view.concludeDragOperation(drag)
        #expect(record.drops.isEmpty)
        for _ in 0 ..< 100 where record.drops.isEmpty {
            try await Task.sleep(for: Timing.treeDropSettle / 10)
        }
        #expect(record.drops == [files])
    }

    @Test func textLinksMovesAndDropsWithoutAnOpenerAreRefused() throws {
        let record = Record()
        let view = area(record)
        let web = try FakeFileDrag([#require(URL(string: "https://example.com/a"))], at: .zero)
        let moveOnly = FakeFileDrag(files, at: .zero, operations: .move)
        let text = FakeFileDrag([], at: .zero)
        text.draggingPasteboard.setString("alpha", forType: .string)
        for drag in [web, moveOnly, text] {
            #expect(view.draggingEntered(drag) == [])
            #expect(!view.performDragOperation(drag))
            drag.release()
        }
        view.onDrop = nil
        let drag = FakeFileDrag(files, at: .zero)
        defer { drag.release() }
        #expect(view.draggingEntered(drag) == [])
        #expect(!view.performDragOperation(drag))
        #expect(record.hovers.isEmpty && record.drops.isEmpty)
    }

    /// In the real project window: the pane's area lies in front of the editor's text view (which takes files as text
    /// itself) and over all of it, and clicks go through it to the text.
    @Test func theAreaCoversTheEditorAndClicksReachTheText() async throws {
        let shot = try #require(await BranchSnapshotWindow(BranchSnapshotWindow.Options()))
        let file = shot.workspace.project.url.appending(path: "one.txt")
        shot.project.fixture.textFiles.setText("alpha", at: file, fingerprint: FakeTextFileService.fingerprint(1))
        await shot.workspace.editorTabs.open(file, mode: .permanent)
        shot.window.orderFront(nil)
        try await Task.sleep(for: SnapshotRenderer.settleTime)
        let content = try #require(shot.window.contentView)
        let views = Self.descendants(of: content)
        let text = try #require(views.firstIndex { ($0 as? NSTextView)?.string == "alpha" })
        let scroll = try #require(views[text].enclosingScrollView)
        let editor = scroll.convert(scroll.bounds, to: nil)
        let centre = NSPoint(x: editor.midX, y: editor.midY)
        let area = try #require(views.lastIndex {
            $0 is FileOpenDropView && $0.convert($0.bounds, to: nil).contains(editor.insetBy(dx: 1, dy: 1))
        })
        #expect(area > text, "in front: later in the view tree")
        let hit = try #require(content.hitTest(content.superview?.convert(centre, from: nil) ?? centre))
        #expect(hit.isDescendant(of: scroll), "a click at the centre goes to \(type(of: hit))")
        await shot.close()
    }

    /// Back to front, as AppKit draws them.
    private static func descendants(of view: NSView) -> [NSView] {
        view.subviews.flatMap { [$0] + descendants(of: $0) }
    }
}
