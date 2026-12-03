import Foundation
@testable import Kite
import Testing

/// DRAGTABS: a terminal may drop into either strip, a file or diff tab only into the editor strip; a drop acts only
/// when its payload names the dragged tab, and ends the drag either way.
@MainActor
struct TabStripDragStateTests {
    @Test func aTerminalDropsAnywhereAFileOnlyInTheEditorStrip() {
        let state = TabStripDragState()
        #expect(!state.accepts(.editor), "no drag in flight")
        state.begin(.panelTerminal(UUID()), isTerminal: true)
        #expect(state.accepts(.panel) && state.accepts(.editor))
        state.begin(.editorTab(UUID()), isTerminal: false)
        #expect(state.accepts(.editor))
        #expect(!state.accepts(.panel))
    }

    @Test func onlyTheDraggedTabsPayloadDrops() {
        let state = TabStripDragState()
        let item = TabStripDragState.Item.editorTab(UUID())
        state.begin(item, isTerminal: true)
        state.target = .init(strip: .panel, slot: 1)
        #expect(state.takeDragged(payload: "some text") == nil)
        #expect(state.target == nil)
        #expect(!state.accepts(.editor), "a foreign drop ends the drag too")

        state.begin(item, isTerminal: true)
        #expect(state.takeDragged(payload: TabStripDragState.payload(of: item)) == item)
        #expect(state.takeDragged(payload: TabStripDragState.payload(of: item)) == nil, "once")
    }

    @Test func chipFramesComeBackInStripOrderWithoutMissingChips() {
        let state = TabStripDragState()
        let ids = [UUID(), UUID(), UUID()]
        state.setChipFrame(CGRect(x: 0, y: 0, width: 10, height: 1), of: ids[0], in: .panel)
        state.setChipFrame(CGRect(x: 20, y: 0, width: 10, height: 1), of: ids[2], in: .panel)
        state.setChipFrame(CGRect(x: 99, y: 0, width: 10, height: 1), of: ids[1], in: .editor)
        #expect(state.chipFrames(ids, in: .panel).map(\.minX) == [0, 20])
        state.setChipFrame(nil, of: ids[0], in: .panel)
        #expect(state.chipFrames(ids, in: .panel).map(\.minX) == [20])
    }
}
