@testable import Kite
import Testing

/// ⌘W (DECISIONS 2026-11-09): the terminal tab while the terminal has focus; the active editor tab while the editor
/// has focus, or from outside both while the project window is in front; otherwise the window; nothing without one.
/// Every combination of the six inputs is checked, and the rows below name the cases that matter.
struct CloseCommandRouterTests {
    private typealias Route = CloseCommandRouter.Route

    /// One input set, with the names the rows read by.
    private struct Inputs {
        var terminalFocused = false
        var terminalTabs = false
        var editorFocused = false
        var editorTab = false
        var front = true
        var window = true

        var route: Route {
            CloseCommandRouter.route(
                terminalFocused: terminalFocused, hasTerminalTabs: terminalTabs,
                editorFocused: editorFocused, hasEditorTab: editorTab,
                isProjectWindowFront: front, hasWindow: window
            )
        }
    }

    /// The route the rules above give, written independently of the router's code.
    private static func expected(_ inputs: Inputs) -> Route {
        let terminalHasIt = inputs.terminalFocused && inputs.terminalTabs
        let editorHasIt = inputs.editorFocused && inputs.editorTab
        let outsideBoth = !inputs.terminalFocused && !inputs.editorFocused
        switch (inputs.window, terminalHasIt, editorHasIt, outsideBoth && inputs.editorTab && inputs.front) {
        case (false, _, _, _): return Route.none
        case (true, true, _, _): return .closeTerminalTab
        case (true, false, true, _), (true, false, false, true): return .closeEditorTab
        case (true, false, false, false): return .closeWindow
        }
    }

    @Test(arguments: 0 ..< 64)
    func everyCombination(bits: Int) {
        let flags = (0 ..< 6).map { bits & (1 << $0) != 0 }
        let inputs = Inputs(
            terminalFocused: flags[0], terminalTabs: flags[1], editorFocused: flags[2], editorTab: flags[3],
            front: flags[4], window: flags[5]
        )
        #expect(inputs.route == Self.expected(inputs), "\(inputs)")
    }

    private static let rows: [(name: String, inputs: Inputs, route: Route)] = [
        ("terminal, tabs", Inputs(terminalFocused: true, terminalTabs: true, editorTab: true), .closeTerminalTab),
        ("editor, active tab", Inputs(terminalTabs: true, editorFocused: true, editorTab: true), .closeEditorTab),
        ("editor, no tab", Inputs(terminalTabs: true, editorFocused: true), .closeWindow),
        ("outside both, active tab", Inputs(terminalTabs: true, editorTab: true), .closeEditorTab),
        ("outside both, no tab", Inputs(terminalTabs: true), .closeWindow),
        ("terminal, no terminal tabs, editor tab", Inputs(terminalFocused: true, editorTab: true), .closeWindow),
        ("terminal, no tabs at all", Inputs(terminalFocused: true), .closeWindow),
        ("another window in front", Inputs(terminalTabs: true, editorTab: true, front: false), .closeWindow),
        ("no window", Inputs(terminalFocused: true, terminalTabs: true, editorTab: true, window: false), Route.none),
    ]

    @Test(arguments: rows.indices)
    func namedCase(index: Int) {
        let row = Self.rows[index]
        #expect(row.inputs.route == row.route, "\(row.name)")
    }

    /// The menu title follows the route, so the new case reads Close Tab.
    @Test func theTitleFollowsTheRoute() {
        #expect(Inputs(editorTab: true).route.closesTab)
        #expect(!Inputs().route.closesTab)
        #expect(!Inputs(editorTab: true, front: false).route.closesTab)
    }
}
