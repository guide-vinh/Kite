@testable import Kite
import Testing

/// ⌘W: the terminal tab while the terminal has focus, the active editor tab while the editor has focus, otherwise
/// the window; nothing without a window. Every combination of the five inputs is checked.
struct CloseCommandRouterTests {
    private typealias Route = CloseCommandRouter.Route

    /// The route the rules above give, written independently of the router's code.
    private static func expected(
        terminalFocused: Bool, terminalTabs: Bool, editorFocused: Bool, editorTab: Bool, window: Bool
    ) -> Route {
        switch (window, terminalFocused && terminalTabs, editorFocused && editorTab) {
        case (false, _, _): Route.none
        case (true, true, _): .closeTerminalTab
        case (true, false, true): .closeEditorTab
        case (true, false, false): .closeWindow
        }
    }

    @Test(arguments: 0 ..< 32)
    func everyCombination(bits: Int) {
        let flags = (0 ..< 5).map { bits & (1 << $0) != 0 }
        let route = CloseCommandRouter.route(
            terminalFocused: flags[0], hasTerminalTabs: flags[1],
            editorFocused: flags[2], hasEditorTab: flags[3], hasWindow: flags[4]
        )
        #expect(route == Self.expected(
            terminalFocused: flags[0], terminalTabs: flags[1], editorFocused: flags[2], editorTab: flags[3],
            window: flags[4]
        ))
    }

    @Test func focusedTerminalWithTabsClosesTheTerminalTab() {
        let route = CloseCommandRouter.route(
            terminalFocused: true, hasTerminalTabs: true, editorFocused: false, hasEditorTab: true, hasWindow: true
        )
        #expect(route == .closeTerminalTab)
    }

    @Test func focusedEditorWithAnActiveTabClosesTheEditorTab() {
        let route = CloseCommandRouter.route(
            terminalFocused: false, hasTerminalTabs: true, editorFocused: true, hasEditorTab: true, hasWindow: true
        )
        #expect(route == .closeEditorTab)
    }

    @Test func focusedEditorWithoutAnActiveTabClosesTheWindow() {
        let route = CloseCommandRouter.route(
            terminalFocused: false, hasTerminalTabs: true, editorFocused: true, hasEditorTab: false, hasWindow: true
        )
        #expect(route == .closeWindow)
    }

    @Test func nothingFocusedClosesTheWindow() {
        let route = CloseCommandRouter.route(
            terminalFocused: false, hasTerminalTabs: true, editorFocused: false, hasEditorTab: true, hasWindow: true
        )
        #expect(route == .closeWindow)
    }

    @Test func focusedTerminalWithoutTabsClosesTheWindow() {
        let route = CloseCommandRouter.route(
            terminalFocused: true, hasTerminalTabs: false, editorFocused: false, hasEditorTab: false, hasWindow: true
        )
        #expect(route == .closeWindow)
    }

    @Test func noWindowRoutesToNone() {
        let route = CloseCommandRouter.route(
            terminalFocused: true, hasTerminalTabs: true, editorFocused: true, hasEditorTab: true, hasWindow: false
        )
        #expect(route == Route.none)
    }
}
