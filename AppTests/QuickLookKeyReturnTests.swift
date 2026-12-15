@testable import Kite
import Testing

/// TREEQL Q07: the window the Quick Look panel opened over gets the keyboard back only when the panel is gone, the app
/// is active, no other window took the key and the window can take it.
@MainActor
struct QuickLookKeyReturnTests {
    private let closedByEsc = QuickLookKeyReturn.State(
        panelVisible: false, appActive: true, hasKeyWindow: false, sourceCanTakeKey: true
    )

    @Test func thePanelClosedWithNoKeyWindowLeftGivesTheKeyBack() {
        #expect(QuickLookKeyReturn.shouldReturn(closedByEsc))
    }

    @Test func theUsersOwnMovesAreKept() {
        var stillOpen = closedByEsc
        stillOpen.panelVisible = true // A click into another Kite window while the panel shows.
        var otherApp = closedByEsc
        otherApp.appActive = false // The user switched to another app.
        var otherWindow = closedByEsc
        otherWindow.hasKeyWindow = true // Another window is key already.
        var sourceGone = closedByEsc
        sourceGone.sourceCanTakeKey = false // Closed or miniaturized.
        for state in [stillOpen, otherApp, otherWindow, sourceGone] {
            #expect(!QuickLookKeyReturn.shouldReturn(state), "\(state)")
        }
    }
}
