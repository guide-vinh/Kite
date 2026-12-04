import ApplicationServices
import CoreGraphics
import Foundation
import LiveCheckCore

/// Window-level driving: ⌘O through the copy's open panel (NSOpenPanel, in the copy's own process), window size by
/// `AXSize`, full screen by ⌃⌘F, the terminal header's Maximize Terminal button.
extension TerminalDriver {
    /// ⌘O, then in the open panel: ⇧⌘G (Go to Folder; to the copy, then to the copy's panel service, `OpenPanelGoTo`),
    /// the folder's path as the field's `AXValue`, Return (to the field's process), and the panel's "Open" button
    /// (AXPress; with no file chosen it opens the folder shown). Waits until the folder is shown.
    func openWithPanel(_ relative: String) async throws {
        try await context.gate.send(KeyStroke(.o, [.command]))
        let panel = try await waitForPanel()
        let goTo = OpenPanelGoTo(context: context, name: "the open panel's Go to Folder field")
        let field = try await goTo.field(in: panel)
        try context.gate.setValue(context.fixture(relative).path, on: field)
        try await Waiter.pause(Timing.settleAfterInput)
        try await goTo.pressReturn(in: field)
        try await Waiter.pause(Timing.settleAfterInput)
        guard let open = AXSearch.first(
            AXQuery(role: kAXButtonRole, title: TerminalLabels.openPanelPrompt),
            under: panel
        )
        else { throw V1CheckError.notFound("the open panel's \"\(TerminalLabels.openPanelPrompt)\" button") }
        try context.gate.press(open)
        try await waitUntilShown(Self.name(of: relative), what: "after ⌘O and the open panel")
    }

    private func waitForPanel() async throws -> AXElement {
        var panel: AXElement?
        let query = AXQuery(role: kAXButtonRole, title: TerminalLabels.openPanelPrompt)
        _ = try await Waiter.until(timeout: Timing.terminalUIWait) {
            panel = TerminalAX.window(containing: query, in: app)
            return panel != nil
        }
        guard let panel else { throw V1CheckError.notFound("the open panel after ⌘O (a window with \"Open\")") }
        return panel
    }

    /// Sets a window's size by `AXSize` (the copy clamps it to its minimum) and returns the size it then has.
    @discardableResult
    func resize(_ window: AXElement, to size: CGSize) async throws -> CGSize {
        var wanted = size
        guard let value = AXValueCreate(.cgSize, &wanted) else { throw V1CheckError.tool("could not make an AXSize") }
        try context.gate.setAttribute(kAXSizeAttribute, to: value, on: window)
        try await Waiter.pause(Timing.stripSettle)
        return TerminalAX.frame(of: window)?.size ?? .zero
    }

    /// Moves a window's top-left corner by `AXPosition` (global top-left coordinates).
    func move(_ window: AXElement, to point: CGPoint) async throws {
        var wanted = point
        guard let value = AXValueCreate(.cgPoint, &wanted)
        else { throw V1CheckError.tool("could not make an AXPosition") }
        try context.gate.setAttribute(kAXPositionAttribute, to: value, on: window)
        try await Waiter.pause(Timing.settleAfterInput)
    }

    /// ⌃⌘F and a wait until the window reports full screen `on`, then a settle pause. HARNESS2: on this macOS ⌃⌘F
    /// posted to the copy did not enter full screen (twice, `20261130-1207`, `-1210`); then the window's full screen
    /// is set the way its green button does (`AXFullScreen`), logged with the copy's full-screen menu item and its
    /// key, so the row still proves maximize and full screen together. Returns how it went in.
    @discardableResult
    func toggleFullScreen(_ window: AXElement, to on: Bool) async throws -> String {
        try await context.gate.send(KeyStroke(.f, [.control, .command]))
        if try await Waiter.until(timeout: Timing.fullScreenWait, { TerminalAX.isFullScreen(window) == on }) {
            try await Waiter.pause(Timing.fullScreenSettle)
            return "⌃⌘F"
        }
        context.log("⌃⌘F did not \(on ? "enter" : "leave") full screen; \(fullScreenMenuReadout()); "
            + "setting AXFullScreen (the green button's action)")
        try context.gate.setAttribute("AXFullScreen", to: on ? kCFBooleanTrue : kCFBooleanFalse, on: window)
        guard try await Waiter.until(timeout: Timing.fullScreenWait, { TerminalAX.isFullScreen(window) == on }) else {
            throw V1CheckError.timedOut("full screen \(on ? "entered" : "left") after ⌃⌘F and AXFullScreen")
        }
        try await Waiter.pause(Timing.fullScreenSettle)
        return "AXFullScreen"
    }

    /// The copy's menu items about full screen with their key (`AXMenuItemCmdChar`, `AXMenuItemCmdModifiers`).
    private func fullScreenMenuReadout() -> String {
        guard let bar = app.menuBar else { return "no menu bar" }
        let items = AXSearch.all(AXQuery(role: kAXMenuItemRole), under: bar)
            .filter { ($0.title ?? "").localizedCaseInsensitiveContains("full screen") }
        guard !items.isEmpty else { return "no full-screen menu item" }
        return items.map { item in
            let key = item.string(kAXMenuItemCmdCharAttribute) ?? "none"
            let modifiers = (item.attribute(kAXMenuItemCmdModifiersAttribute) as? Int).map(String.init) ?? "?"
            return "\"\(item.title ?? "")\" key \(key) modifiers \(modifiers)"
        }.joined(separator: ", ")
    }

    func maximizeButton(in window: AXElement) throws -> AXElement {
        guard let button = TerminalAX.button(TerminalLabels.maximizeButton, under: window) else {
            throw V1CheckError.notFound("the terminal header's \"\(TerminalLabels.maximizeButton)\" button")
        }
        return button
    }

    /// Whether the terminal is maximized (`MaximizedLayout`): it covers most of the window and the rail is kept
    /// collapsed (no Expand / Collapse Rail button) or gone.
    func isMaximized(_ window: AXElement) -> Bool {
        maximizedLayout(of: window).isMaximized
    }

    /// The Accessibility readings `isMaximized` judges.
    func maximizedLayout(of window: AXElement) -> MaximizedLayout {
        let rail = workspace.rail(in: window)
        let toggle = [V1Labels.expandRail, V1Labels.collapseRail].contains { label in
            TerminalAX.button(label, under: rail ?? window) != nil
        }
        return MaximizedLayout(
            terminal: workspace.terminal(in: window).flatMap(TerminalAX.frame(of:)),
            window: TerminalAX.frame(of: window),
            railShown: rail != nil,
            railToggleShown: toggle,
            railFrame: rail.flatMap(TerminalAX.frame(of:))
        )
    }

    /// Presses Maximize Terminal (or Restore: the same button) and waits for the state `maximized`.
    func pressMaximize(in window: AXElement, expecting maximized: Bool) async throws {
        try context.gate.press(maximizeButton(in: window))
        guard try await Waiter.until(timeout: Timing.terminalUIWait, { isMaximized(window) == maximized }) else {
            throw V1CheckError.timedOut("terminal \(maximized ? "maximized" : "restored") after the button; saw "
                + describeMaximized(window))
        }
    }

    /// The rail and frames `isMaximized` read, for messages.
    func describeMaximized(_ window: AXElement) -> String {
        let layout = maximizedLayout(of: window)
        let terminal = layout.terminal.map(TerminalGeometry.describe) ?? "no terminal"
        let whole = layout.window.map(TerminalGeometry.describe) ?? "no frame"
        let screen = TerminalAX.isFullScreen(window) ? "full screen" : "not full screen"
        return "\(layout.railSummary), terminal \(terminal) in window \(whole), \(screen)"
    }

    /// Cleanup: leaves full screen and restores a maximized terminal in the front window, if so.
    func leaveFullScreenAndMaximize() async {
        await logging("leaving full screen / maximized terminal") {
            let window = try window()
            if TerminalAX.isFullScreen(window) {
                try await toggleFullScreen(window, to: false)
            }
            if isMaximized(window) {
                try await pressMaximize(in: window, expecting: false)
            }
        }
    }

    /// The main / bottom split (an `AXSplitGroup` with a horizontal splitter): its panes top to bottom and the
    /// splitter, or `nil`.
    func mainBottomSplit(in window: AXElement) -> (main: AXElement, splitter: AXElement, bottom: AXElement)? {
        for split in AXSearch.all(AXQuery(role: kAXSplitGroupRole), under: window) {
            let children = split.children
            guard let splitter = children.first(where: { $0.role == kAXSplitterRole }),
                  splitter.string(kAXOrientationAttribute) == kAXHorizontalOrientationValue
            else { continue }
            let panes = children.filter { $0.role != kAXSplitterRole }
                .sorted { (TerminalAX.frame(of: $0)?.minY ?? 0) < (TerminalAX.frame(of: $1)?.minY ?? 0) }
            if let main = panes.first, let bottom = panes.last, panes.count >= 2 {
                return (main, splitter, bottom)
            }
        }
        return nil
    }

    /// A PID-posted click in the middle of the terminal panel (below its header), to give the terminal view the
    /// keyboard focus when it has no Accessibility text area. The real cursor does not move.
    func clickIntoTerminal(_ window: AXElement) async throws {
        guard let bottom = mainBottomSplit(in: window)?.bottom, let frame = TerminalAX.frame(of: bottom) else {
            throw V1CheckError.notFound("the terminal panel (the lower pane of the main / bottom split)")
        }
        context.log("terminal focus: PID-posted click in the terminal panel (the real cursor does not move)")
        try await context.gate.click(at: CGPoint(x: frame.midX, y: frame.midY))
    }

    /// The frames that make up the window's layout (window, rail, terminal, every split pane), for "exactly as
    /// before" comparisons.
    func layout(of window: AXElement) -> [String: CGRect] {
        var frames: [String: CGRect] = [:]
        frames["window"] = TerminalAX.frame(of: window)
        frames["rail"] = workspace.rail(in: window).flatMap(TerminalAX.frame(of:))
        frames["terminal"] = workspace.terminal(in: window).flatMap(TerminalAX.frame(of:))
        for (index, split) in AXSearch.all(AXQuery(role: kAXSplitGroupRole), under: window).enumerated() {
            for (child, element) in split.children.enumerated() {
                frames["split\(index).\(child)"] = TerminalAX.frame(of: element)
            }
        }
        return frames
    }

    /// `names` with their frames before and after (`window 0,31 1024×677 → 0,31 1100×677`), for messages.
    static func describeChanges(_ names: [String], _ before: [String: CGRect], _ after: [String: CGRect]) -> String {
        names.map { name in
            let old = before[name].map(TerminalGeometry.describe) ?? "none"
            let new = after[name].map(TerminalGeometry.describe) ?? "none"
            return "\(name) \(old) → \(new)"
        }.joined(separator: "; ")
    }

    /// The names of the layout frames that differ between `before` and `after` (beyond rounding).
    static func changed(_ before: [String: CGRect], _ after: [String: CGRect]) -> [String] {
        Set(before.keys).union(after.keys).sorted().filter { key in
            guard let old = before[key], let new = after[key] else { return true }
            return !TerminalGeometry.same(old, new)
        }
    }
}
