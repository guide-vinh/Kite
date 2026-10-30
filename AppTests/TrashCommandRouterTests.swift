@testable import Kite
import Testing

/// File > Move to Trash (⌘⌫) is enabled only with tree focus, a selection and no terminal or editor focus.
struct TrashCommandRouterTests {
    @Test func treeFocusWithSelectionEnables() {
        #expect(TrashCommandRouter.isEnabled(
            treeFocused: true,
            terminalFocused: false,
            editorFocused: false,
            hasSelection: true
        ))
    }

    @Test(arguments: [true, false])
    func terminalFocusDisables(treeFocused: Bool) {
        #expect(!TrashCommandRouter.isEnabled(
            treeFocused: treeFocused,
            terminalFocused: true,
            editorFocused: false,
            hasSelection: true
        ))
    }

    @Test func noSelectionDisables() {
        #expect(!TrashCommandRouter.isEnabled(
            treeFocused: true,
            terminalFocused: false,
            editorFocused: false,
            hasSelection: false
        ))
    }

    @Test func noTreeFocusDisables() {
        #expect(!TrashCommandRouter.isEnabled(
            treeFocused: false,
            terminalFocused: false,
            editorFocused: false,
            hasSelection: true
        ))
    }

    /// The editor's text view has focus: ⌘⌫ must reach it (delete to line start), never trash the tree selection.
    @Test(arguments: [true, false])
    func editorFocusDisables(treeFocused: Bool) {
        #expect(!TrashCommandRouter.isEnabled(
            treeFocused: treeFocused, terminalFocused: false, editorFocused: true, hasSelection: true
        ))
    }
}
