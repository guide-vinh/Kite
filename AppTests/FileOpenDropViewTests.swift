import AppKit
@testable import Kite
import SwiftUI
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

    /// In the real project window: the pane's area lies in front of everything that would take the files before it, the
    /// editor's text view and the strip's `onDrop`, and clicks go through it to the text and the strip.
    @Test func theAreaCoversTheStripAndTheEditorAndClicksGoThroughIt() async throws {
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
        let area = try #require(views.firstIndex { $0 is FileOpenDropView })
        let frame = views[area].convert(views[area].bounds, to: nil)
        #expect(frame.contains(editor.insetBy(dx: 1, dy: 1)))
        #expect(frame.maxY - editor.maxY >= Layout.editorTabBandHeight.base, "the strip above it too")
        let rivals = views.indices.filter { index in
            let other = views[index].convert(views[index].bounds, to: nil)
            return index != area && !views[index].registeredDraggedTypes.isEmpty && frame.insetBy(dx: 1, dy: 1)
                .intersects(other)
        }
        #expect(
            rivals.contains { views[$0].registeredDraggedTypes.contains(.init("public.item")) },
            "the strip's onDrop"
        )
        #expect((rivals + [text]).allSatisfy { $0 < area }, "in front: later in the view tree")
        for point in [NSPoint(x: editor.midX, y: editor.midY), NSPoint(x: frame.midX, y: frame.maxY - 1)] {
            let hit = content.hitTest(content.superview?.convert(point, from: nil) ?? point)
            #expect(hit != nil && !(hit is FileOpenDropView), "a click at \(point)")
        }
        let centre = NSPoint(x: editor.midX, y: editor.midY)
        let hit = content.hitTest(content.superview?.convert(centre, from: nil) ?? centre)
        #expect(hit?.isDescendant(of: scroll) == true, "a click on the text")
        await shot.close()
    }

    /// While a tab is dragged the pane has no area: in front of the strips it kept the tab from their `onDrop` (hosted
    /// run 48765560149, a tab dragged to the other pane did not move). It is back after the drag.
    @Test(arguments: [false, true])
    func aPaneHasNoAreaWhileATabIsDragged(isTabDragged: Bool) async throws {
        let side = Layout.editorTabBandHeight.base * 4
        let pane = Color.clear.frame(width: side, height: side).modifier(EditorPaneFileDrop(
            project: URL(filePath: "/project"), pane: .primary, bandHeight: Layout.editorTabBandHeight.base,
            showsTerminal: false, takesFiles: !isTabDragged, isHovered: .constant(false)
        ))
        let window = NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: side, height: side), styleMask: [.borderless], backing: .buffered,
            defer: false
        )
        window.isReleasedWhenClosed = false
        window.contentView = NSHostingView(rootView: pane)
        window.orderFront(nil)
        defer { window.close() }
        try await Task.sleep(for: SnapshotRenderer.settleTime)
        let content = try #require(window.contentView)
        #expect(Self.descendants(of: content).contains { $0 is FileOpenDropView } == !isTabDragged)
    }

    /// Back to front, as AppKit draws them.
    private static func descendants(of view: NSView) -> [NSView] {
        view.subviews.flatMap { [$0] + descendants(of: $0) }
    }
}
