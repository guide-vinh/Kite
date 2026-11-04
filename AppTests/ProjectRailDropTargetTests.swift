import CoreGraphics
import Foundation
@testable import Kite
import os
import Testing

/// Drag-to-reorder arithmetic (`ProjectRailDropTarget`) and the view model's drop, over the fake source.
@MainActor
struct ProjectRailDropTargetTests {
    /// Three collapsed rows: 8 pt top padding, 40 pt rows, 4 pt gaps → rows at 8…48, 52…92, 96…136.
    private let frames = ProjectRailDropTarget.rowFrames(count: 3, top: 8, rowHeight: 40, gap: 4)

    @Test func rowFramesStackWithTheGap() {
        #expect(frames.map(\.minY) == [8, 52, 96])
        #expect(frames.map(\.maxY) == [48, 92, 136])
        #expect(ProjectRailDropTarget.rowFrames(count: 0, top: 8, rowHeight: 40, gap: 4).isEmpty)
    }

    @Test func slotFollowsTheRowMiddles() {
        #expect(ProjectRailDropTarget.slot(forY: 0, rowFrames: frames) == 0)
        #expect(ProjectRailDropTarget.slot(forY: 27, rowFrames: frames) == 0) // Above the first middle (28).
        #expect(ProjectRailDropTarget.slot(forY: 29, rowFrames: frames) == 1)
        #expect(ProjectRailDropTarget.slot(forY: 73, rowFrames: frames) == 2) // Below the second middle (72).
        #expect(ProjectRailDropTarget.slot(forY: 117, rowFrames: frames) == 3)
        #expect(ProjectRailDropTarget.slot(forY: 500, rowFrames: frames) == 3)
        #expect(ProjectRailDropTarget.slot(forY: 50, rowFrames: []) == 0) // Empty rail.
    }

    @Test func offsetMovesUpAndDown() {
        #expect(ProjectRailDropTarget.offset(from: 2, toSlot: 0, count: 3) == -2) // Up to the top.
        #expect(ProjectRailDropTarget.offset(from: 2, toSlot: 1, count: 3) == -1)
        #expect(ProjectRailDropTarget.offset(from: 0, toSlot: 2, count: 3) == 1) // Between rows 1 and 2.
        #expect(ProjectRailDropTarget.offset(from: 0, toSlot: 3, count: 3) == 2) // Down to the end.
    }

    @Test func ownSlotsAndOutOfRangeAreNoOps() {
        #expect(ProjectRailDropTarget.offset(from: 1, toSlot: 1, count: 3) == 0) // Above itself.
        #expect(ProjectRailDropTarget.offset(from: 1, toSlot: 2, count: 3) == 0) // Below itself.
        #expect(ProjectRailDropTarget.offset(from: 1, toSlot: 4, count: 3) == 0)
        #expect(ProjectRailDropTarget.offset(from: 3, toSlot: 0, count: 3) == 0)
        #expect(ProjectRailDropTarget.offset(from: 0, toSlot: 0, count: 0) == 0) // Empty rail.
    }

    @Test func insertionLineSitsInTheGaps() {
        #expect(ProjectRailDropTarget.lineY(forSlot: 0, rowFrames: frames, gap: 4) == 6)
        #expect(ProjectRailDropTarget.lineY(forSlot: 1, rowFrames: frames, gap: 4) == 50)
        #expect(ProjectRailDropTarget.lineY(forSlot: 3, rowFrames: frames, gap: 4) == 138)
        #expect(ProjectRailDropTarget.lineY(forSlot: 4, rowFrames: frames, gap: 4) == nil)
        #expect(ProjectRailDropTarget.lineY(forSlot: 0, rowFrames: [], gap: 4) == nil)
    }

    @Test func dropPassesTheOffsetToTheSource() {
        let (viewModel, source) = makeViewModel()
        viewModel.beginDrag(urls[2])
        #expect(viewModel.dropDragged(atSlot: 0, payload: key(urls[2])))
        #expect(source.moves.map(\.1) == [-2])
        #expect(source.openProjectURLs == [urls[2], urls[0], urls[1]])
        #expect(viewModel.draggedProject == nil)
        viewModel.beginDrag(urls[0])
        #expect(viewModel.dropDragged(atSlot: 1, payload: key(urls[0]))) // Its own place: accepted, nothing moves.
        #expect(source.moves.count == 1)
        viewModel.beginDrag(urls[2])
        viewModel.dropDragged(atSlot: 3, payload: key(urls[2]))
        #expect(source.moves.map(\.0) == [urls[2], urls[2]])
        #expect(source.moves.map(\.1) == [-2, 2])
        #expect(source.openProjectURLs == urls)
    }

    /// Brief 28b fix round 3: without a drag in flight a drop does nothing, even one carrying a tile's path key.
    @Test func dropWithoutADragDoesNothing() {
        let (viewModel, source) = makeViewModel()
        #expect(!viewModel.dropDragged(atSlot: 0, payload: key(urls[2])))
        #expect(!viewModel.dropDragged(atSlot: 0, payload: nil))
        #expect(source.moves.isEmpty)
        #expect(viewModel.draggedProject == nil)
    }

    /// A rail drag that ended off the rail leaves `draggedProject` stale; text from elsewhere dropped later (or an
    /// unloadable payload) moves nothing and clears it, so a second foreign drop has nothing stale to move.
    @Test func foreignPayloadDoesNothingAndClearsTheStaleDrag() {
        let (viewModel, source) = makeViewModel()
        viewModel.beginDrag(urls[2])
        #expect(!viewModel.dropDragged(atSlot: 0, payload: "some text from another app"))
        #expect(viewModel.draggedProject == nil)
        #expect(!viewModel.dropDragged(atSlot: 0, payload: key(urls[2])))
        viewModel.beginDrag(urls[2])
        #expect(!viewModel.dropDragged(atSlot: 0, payload: nil))
        #expect(viewModel.draggedProject == nil)
        viewModel.beginDrag(urls[2])
        #expect(!viewModel.dropDragged(atSlot: 0, payload: key(urls[1]))) // Another tile's key: not this drag.
        #expect(source.moves.isEmpty)
        #expect(source.openProjectURLs == urls)
    }

    /// A new drag replaces a stale one: only the new tile's payload moves, and it moves the new tile.
    @Test func newDragReplacesAStaleOne() {
        let (viewModel, source) = makeViewModel()
        viewModel.beginDrag(urls[0])
        viewModel.beginDrag(urls[2])
        #expect(viewModel.draggedProject == urls[2])
        #expect(viewModel.dropDragged(atSlot: 0, payload: key(urls[2])))
        #expect(source.moves.map(\.0) == [urls[2]])
        #expect(source.openProjectURLs == [urls[2], urls[0], urls[1]])
    }

    private let urls = ["a", "b", "c"].map { URL(filePath: "/projects/\($0)", directoryHint: .isDirectory) }

    private func key(_ url: URL) -> String {
        ProjectAvatarColor.pathKey(of: url)
    }

    private func makeViewModel() -> (ProjectRailViewModel, FakeProjectRailSource) {
        let source = FakeProjectRailSource(urls)
        let viewModel = ProjectRailViewModel(
            source: source, switcher: FakeProjectWindowSwitcher(), revealer: FakeFileRevealer(),
            pasteboard: FakePasteboardWriter(), opener: FakeProjectOpener(), settings: FakeSettingsStore(),
            announcer: FakeProjectRailAnnouncer(),
            logger: Logger(subsystem: "kite.tests", category: "ProjectRailDropTargetTests")
        )
        return (viewModel, source)
    }
}
