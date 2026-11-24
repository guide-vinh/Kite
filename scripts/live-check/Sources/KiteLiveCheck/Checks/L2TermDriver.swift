import ApplicationServices
import Foundation
import LiveCheckCore

/// Driving the Kite terminal for the LC2 pill and scrollback checks, built on `T43Driver` → `TerminalDriver` →
/// `V1Workspace` (projects, Kite engine, typing, focus, closing). What this adds: the view read as numbered lines
/// (`L2ScrollView`), the scrollback moves by key (posted to the copy's PID, with the fn flag a real keyboard sets on
/// these keys) or by View menu item (AXPress), the items' enabled state and shortcut, and the "New output" pill.
@MainActor
struct L2TermDriver {
    let t43: T43Driver

    init(context: CheckContext) {
        t43 = T43Driver(context: context)
    }

    var context: CheckContext {
        t43.context
    }

    var terminal: TerminalDriver {
        t43.terminal
    }

    var workspace: V1Workspace {
        t43.workspace
    }

    /// The four moves in View menu order, with their key and item title.
    enum Move: CaseIterable {
        case pageUp, pageDown, top, bottom

        var stroke: KeyStroke {
            switch self {
            case .pageUp: KeyStroke(.pageUp, [.command, .function])
            case .pageDown: KeyStroke(.pageDown, [.command, .function])
            case .top: KeyStroke(.home, [.command, .function])
            case .bottom: KeyStroke(.end, [.command, .function])
            }
        }

        var itemTitle: String {
            switch self {
            case .pageUp: L2Labels.scrollPageUp
            case .pageDown: L2Labels.scrollPageDown
            case .top: L2Labels.scrollToTop
            case .bottom: L2Labels.scrollToBottom
            }
        }

        /// The shortcut text the View menu shows (`MenuShortcut`: ⇞ ⇟ ↖ ↘).
        var shortcutText: String {
            switch self {
            case .pageUp: "⌘⇞"
            case .pageDown: "⌘⇟"
            case .top: "⌘↖"
            case .bottom: "⌘↘"
            }
        }
    }

    /// The shown terminal's view as numbered lines of `prefix`.
    func view(_ prefix: String) -> L2ScrollView {
        L2ScrollView(text: workspace.terminalText, prefix: prefix)
    }

    /// Waits until the view satisfies `test`; returns the last reading.
    func waitForView(
        _ prefix: String,
        timeout: Duration = Timing.l2ScrollWait,
        _ test: (L2ScrollView) -> Bool
    ) async throws -> L2ScrollView {
        var last = view(prefix)
        _ = try await Waiter.until(timeout: timeout) {
            last = view(prefix)
            return test(last)
        }
        return last
    }

    /// One move by its key (focus stays in the terminal: the key goes to the copy's menu first).
    func press(_ move: Move) async throws {
        try await workspace.focusTerminal()
        try await context.gate.send(move.stroke)
    }

    /// One move by its View menu item (AXPress).
    func choose(_ move: Move) async throws {
        try await workspace.focusTerminal()
        try context.gate.pressMenuItem([L2Labels.viewMenu, move.itemTitle])
    }

    func item(_ move: Move) -> AXElement? {
        AXSearch.menuItem(path: [L2Labels.viewMenu, move.itemTitle], in: context.app)
    }

    /// "Scroll Page Up: enabled true, ⌘⇞, help …" for the readout.
    func describeItem(_ move: Move) -> String {
        guard let item = item(move) else { return "\(move.itemTitle): no menu item" }
        let enabled = item.isEnabled.map(String.init) ?? "?"
        return "\(move.itemTitle): enabled \(enabled), shortcut \(shortcut(of: item) ?? "none"), help "
            + (item.help ?? "none")
    }

    func shortcut(of item: AXElement) -> String? {
        L2Menu.shortcut(of: item)
    }

    /// The "New output" pill of the front window while it shows (an AX button only while shown).
    func pill() -> AXElement? {
        guard let window = workspace.frontWindow else { return nil }
        return AXSearch.first(AXQuery(role: kAXButtonRole, label: L2Labels.newOutputTitle), under: window)
    }

    /// The keyboard is in the shown project's Kite terminal.
    func terminalHasFocus() -> Bool {
        guard let window = workspace.frontWindow, let area = workspace.terminal(in: window),
              let focused = context.app.focusedElement else { return false }
        return CFEqual(focused.raw, area.raw)
    }

    /// The terminal text area's frame, for the pill's place.
    func terminalFrame() -> CGRect? {
        workspace.frontWindow.flatMap { workspace.terminal(in: $0) }.flatMap(TerminalAX.frame(of:))
    }

    /// `seq -f '<prefix>%04g' 1 <count>`: numbered lines the view is read by.
    static func numbered(_ prefix: String, _ count: Int) -> String {
        "seq -f '\(prefix)%04g' 1 \(count)"
    }
}
