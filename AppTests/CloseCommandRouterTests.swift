@testable import Kite
import Testing

struct CloseCommandRouterTests {
    @Test func focusedTerminalWithTabsClosesTab() {
        #expect(CloseCommandRouter.route(terminalFocused: true, hasTabs: true, hasWindow: true) == .closeTab)
    }

    @Test func unfocusedTerminalClosesWindow() {
        #expect(CloseCommandRouter.route(terminalFocused: false, hasTabs: true, hasWindow: true) == .closeWindow)
    }

    @Test func noTabsClosesWindow() {
        #expect(CloseCommandRouter.route(terminalFocused: true, hasTabs: false, hasWindow: true) == .closeWindow)
        #expect(CloseCommandRouter.route(terminalFocused: false, hasTabs: false, hasWindow: true) == .closeWindow)
    }

    @Test(arguments: [(true, true), (true, false), (false, true), (false, false)])
    func noWindowRoutesToNone(terminalFocused: Bool, hasTabs: Bool) {
        let route = CloseCommandRouter.route(terminalFocused: terminalFocused, hasTabs: hasTabs, hasWindow: false)
        #expect(route == CloseCommandRouter.Route.none)
    }
}
