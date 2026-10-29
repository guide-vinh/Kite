@testable import Kite
import Testing

struct CloseCommandRouterTests {
    @Test func focusedTerminalWithTabsClosesTab() {
        #expect(CloseCommandRouter.route(terminalFocused: true, hasTabs: true) == .closeTab)
    }

    @Test func unfocusedTerminalClosesWindow() {
        #expect(CloseCommandRouter.route(terminalFocused: false, hasTabs: true) == .closeWindow)
    }

    @Test func noTabsClosesWindow() {
        #expect(CloseCommandRouter.route(terminalFocused: true, hasTabs: false) == .closeWindow)
        #expect(CloseCommandRouter.route(terminalFocused: false, hasTabs: false) == .closeWindow)
    }
}
