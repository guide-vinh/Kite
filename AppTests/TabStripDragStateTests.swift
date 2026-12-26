import Foundation
@testable import Kite
import Testing

/// DRAGTABS: a terminal may drop into either strip, a file or diff tab only into the editor strip; a drop acts only
/// when its payload names the tab dragged at the drop; the drag (and its line) ends once the mouse button is up, so a
/// drag that ended outside leaves nothing for other data dragged over a strip later.
@MainActor
struct TabStripDragStateTests {
    /// The fake mouse button.
    private final class Pointer {
        var isDown = true
    }

    private func state(_ pointer: Pointer, dropGrace: Duration = .milliseconds(1)) -> TabStripDragState {
        TabStripDragState(isPointerDown: { pointer.isDown }, pollInterval: .milliseconds(1), dropGrace: dropGrace)
    }

    @Test func aTerminalDropsAnywhereAFileOnlyInTheEditorStrip() {
        let state = state(Pointer())
        #expect(!state.accepts(.editor), "no drag in flight")
        state.begin(.panelTerminal(UUID()), isTerminal: true)
        #expect(state.accepts(.panel) && state.accepts(.editor))
        state.begin(.editorTab(UUID()), isTerminal: false)
        #expect(state.accepts(.editor))
        #expect(!state.accepts(.panel))
        state.end()
    }

    @Test func onlyTheDraggedTabsPayloadDrops() {
        let item = TabStripDragState.Item.editorTab(UUID())
        #expect(TabStripDragState.dropped(item, payload: "some text") == nil)
        #expect(TabStripDragState.dropped(nil, payload: TabStripDragState.payload(of: item)) == nil)
        #expect(TabStripDragState.dropped(item, payload: TabStripDragState.payload(of: item)) == item)
        let other = TabStripDragState.Item.panelTerminal(UUID())
        #expect(TabStripDragState.dropped(other, payload: TabStripDragState.payload(of: item)) == nil)
    }

    @Test func aDragThatEndsOutsideLeavesNoLineOrStateBehind() async {
        let pointer = Pointer()
        let state = state(pointer)
        state.begin(.panelTerminal(UUID()), isTerminal: true)
        state.target = .init(strip: .editor, slot: 1) // Hovering the editor strip …
        try? await Task.sleep(for: .milliseconds(20)) // `try?`: a test pause; cancellation is not expected.
        #expect(state.dragged != nil, "still dragging while the button is down")
        state.target = nil // … then out of the window, and let go there (or Esc).
        pointer.isDown = false
        #expect(await Poll.until { state.dragged == nil })
        #expect(!state.accepts(.editor) && !state.accepts(.panel), "other data dragged in later shows no line")
        #expect(state.target == nil)
    }

    @Test func theLineGoesWhenTheButtonIsUpEvenIfNoStripSawTheExit() async {
        let pointer = Pointer()
        let state = state(pointer)
        state.begin(.editorTab(UUID()), isTerminal: false)
        state.target = .init(strip: .editor, slot: 0)
        pointer.isDown = false
        #expect(await Poll.until { state.target == nil })
    }

    /// The drop arrives after the button is up: ended by the poll in between, the drag lost its drop.
    @Test func aDropAfterTheButtonIsUpStillFindsTheDraggedTab() async {
        let pointer = Pointer()
        let state = state(pointer, dropGrace: .seconds(60))
        let item = TabStripDragState.Item.panelTerminal(UUID())
        state.begin(item, isTerminal: true, press: 1)
        pointer.isDown = false
        try? await Task.sleep(for: .milliseconds(50)) // `try?`: a test pause; many polls see the button up.
        #expect(state.dragged == item && state.accepts(.editor), "the drop can still be taken")
        state.end(ofPress: 1) // The session's end, after the drop.
        #expect(state.dragged == nil && !state.isDragging)
    }

    @Test func theEndOfAnOldSessionLeavesANewerDragAlone() {
        let state = state(Pointer())
        state.begin(.editorTab(UUID()), isTerminal: false, press: 1)
        let newer = TabStripDragState.Item.editorTab(UUID())
        state.begin(newer, isTerminal: false, press: 2)
        state.end(ofPress: 1)
        #expect(state.dragged == newer)
        state.end(ofPress: 2)
        #expect(state.dragged == nil)
    }

    @Test func aNewDragReplacesTheWatchOfTheLast() async {
        let pointer = Pointer()
        let state = state(pointer)
        state.begin(.editorTab(UUID()), isTerminal: false)
        let second = TabStripDragState.Item.panelTerminal(UUID())
        state.begin(second, isTerminal: true)
        try? await Task.sleep(for: .milliseconds(20)) // `try?`: a test pause; cancellation is not expected.
        #expect(state.dragged == second)
        state.end()
        #expect(state.dragged == nil)
    }

    @Test func chipFramesComeBackInStripOrderWithoutMissingChips() {
        let state = state(Pointer())
        let ids = [UUID(), UUID(), UUID()]
        state.setChipFrame(CGRect(x: 0, y: 0, width: 10, height: 1), of: ids[0], in: .panel)
        state.setChipFrame(CGRect(x: 20, y: 0, width: 10, height: 1), of: ids[2], in: .panel)
        state.setChipFrame(CGRect(x: 99, y: 0, width: 10, height: 1), of: ids[1], in: .editor)
        #expect(state.chipFrames(ids, in: .panel).map(\.minX) == [0, 20])
    }

    @Test func theDragTypeIsKitesOwnNeverText() {
        #expect(TabStripDragItem.type.identifier.hasSuffix(".tab-drag"))
        #expect(TabStripDragItem.type.conforms(to: .data))
        #expect(!TabStripDragItem.type.conforms(to: .text))
        #expect(
            Bundle.main.object(forInfoDictionaryKey: TabStripDragItem.infoKey) as? String
                == TabStripDragItem.type.identifier,
            "declared in the app's Info.plist"
        )
    }
}
