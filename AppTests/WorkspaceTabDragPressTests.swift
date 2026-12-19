import CoreKit
import Foundation
@testable import Kite
import Testing

/// DROPFOCUS (h12-panefocus block A, h3 step 36): split editor, the left pane [x, a], the right pane [b, c] with the
/// keyboard (c opened last). One press on chip a reached two chips' monitors (the dragtabs trace: two "mouse down on
/// chip", two "chip drag session start"), so two begins came for one drag. AppKit keeps the first session (its payload
/// is the drop's); a second begin that replaced the dragged tab made the drop's payload name another tab, and the drop
/// onto chip c moved nothing (strips [2, 2]). Each chip begins through `beginTabDrag(_:from:press:)` and starts its
/// session only when that returns `true`, as `ChipDragSource` does; the session of the first chip that began is the
/// one the drop carries.
@MainActor
struct WorkspaceTabDragPressTests {
    private static let project = URL(filePath: "/projects/alpha", directoryHint: .isDirectory)
    private static let names = ["x.txt", "a.txt", "b.txt", "c.txt"]
    private static let press: TimeInterval = 1234.5

    private func url(_ name: String) -> URL {
        Self.project.appending(path: name)
    }

    /// Left [x, a], right [b, c] with c active and the right pane focused (h12's set-up, files only).
    private func launch(_ fixture: WorkspaceFixture) async throws -> WorkspaceViewModel {
        for (index, name) in Self.names.enumerated() {
            fixture.textFiles.setText(
                name + "\n",
                at: url(name),
                fingerprint: FakeTextFileService.fingerprint(Int64(index))
            )
        }
        let workspace = fixture.makeWorkspace(project: Self.project)
        for name in Self.names.prefix(3) {
            await workspace.editorTabs.open(url(name), mode: .permanent)
        }
        await workspace.splitActiveEditorTab()?.value // b goes right, with the keyboard.
        await workspace.editorTabs.open(url("c.txt"), mode: .permanent)
        try #require(strips(workspace) == [["x.txt", "a.txt"], ["b.txt", "c.txt"]])
        try #require(workspace.editorTabs.panes.focusedPane == .secondary, "the target (right) pane has the keyboard")
        return workspace
    }

    private func strips(_ workspace: WorkspaceViewModel) -> [[String]] {
        EditorPane.allCases.map { workspace.editorTabs.tabs(in: $0).map(\.url.lastPathComponent) }
    }

    private func item(_ workspace: WorkspaceViewModel, _ name: String) throws -> TabStripDragState.Item {
        try .editorTab(#require(workspace.editorTabs.tab(for: url(name))).id)
    }

    /// The chips `sources` (item and strip) each take the same press in order; the first that began starts the
    /// session, whose payload the drop onto slot 1 of the right strip (chip c) carries.
    private func drag(
        _ sources: [(TabStripDragState.Item, TabStripDragState.Strip)], in workspace: WorkspaceViewModel
    ) async throws {
        let began = sources.filter { workspace.beginTabDrag($0.0, from: $0.1, press: Self.press) }
        let session = try #require(began.first?.0, "a session started")
        let payload = TabStripDragState.payload(of: session)
        await workspace.dropDraggedTab(workspace.tabDrag.dragged, on: .secondaryEditor, atSlot: 1, payload: payload)?
            .value
    }

    @Test func aSecondChipUnderTheSamePressDoesNotTakeOverTheDrag() async throws {
        let fixture = WorkspaceFixture()
        let workspace = try await launch(fixture)
        defer { workspace.close() }
        let a = try item(workspace, "a.txt")
        let c = try item(workspace, "c.txt")
        try await drag([(a, .editor), (c, .secondaryEditor)], in: workspace)
        #expect(strips(workspace) == [["x.txt"], ["b.txt", "a.txt", "c.txt"]])
        #expect(!workspace.tabDrag.isDragging)
    }

    @Test func aChipWhoseTabLeftItsStripBeginsNoDrag() async throws {
        let fixture = WorkspaceFixture()
        let workspace = try await launch(fixture)
        defer { workspace.close() }
        let a = try item(workspace, "a.txt")
        let b = try item(workspace, "b.txt")
        // b's chip left behind in the left strip by ⌘\ takes the press first.
        #expect(!workspace.beginTabDrag(b, from: .editor, press: Self.press - 1))
        try await drag([(b, .editor), (a, .editor)], in: workspace)
        #expect(strips(workspace) == [["x.txt"], ["b.txt", "a.txt", "c.txt"]])
    }

    @Test func aNewPressBeginsANewDrag() async throws {
        let fixture = WorkspaceFixture()
        let workspace = try await launch(fixture)
        defer { workspace.close() }
        let a = try item(workspace, "a.txt")
        let c = try item(workspace, "c.txt")
        #expect(workspace.beginTabDrag(c, from: .secondaryEditor, press: Self.press - 1))
        #expect(workspace.beginTabDrag(a, from: .editor, press: Self.press), "another press")
        #expect(workspace.tabDrag.dragged == a)
        workspace.tabDrag.end()
    }
}
