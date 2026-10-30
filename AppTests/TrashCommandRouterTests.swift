@testable import Kite
import Testing

/// File > Move to Trash (⌘⌫) is enabled only with tree focus, a selection and no terminal focus.
struct TrashCommandRouterTests {
    @Test func treeFocusWithSelectionEnables() {
        #expect(TrashCommandRouter.isEnabled(treeFocused: true, terminalFocused: false, hasSelection: true))
    }

    @Test(arguments: [true, false])
    func terminalFocusDisables(treeFocused: Bool) {
        #expect(!TrashCommandRouter.isEnabled(treeFocused: treeFocused, terminalFocused: true, hasSelection: true))
    }

    @Test func noSelectionDisables() {
        #expect(!TrashCommandRouter.isEnabled(treeFocused: true, terminalFocused: false, hasSelection: false))
    }

    @Test func noTreeFocusDisables() {
        #expect(!TrashCommandRouter.isEnabled(treeFocused: false, terminalFocused: false, hasSelection: true))
    }
}
