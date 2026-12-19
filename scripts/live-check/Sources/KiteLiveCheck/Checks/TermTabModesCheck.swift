import ApplicationServices
import Foundation
import LiveCheckCore

/// TT.modes (audit0110): the layout switch with several terminals and the states around it. in-sync, three panel
/// tabs (each prints its own marker), the middle one selected: ⌃⌘T moves all three up with the middle one shown and no
/// "No terminal" panel left; the strip's New Tab opens a fourth there; Maximize in the strip, then ⌃⌘T while
/// maximized brings all four to a visible panel; the panel's Maximize, then ⌃⌘T moves them up to a visible editor
/// area; a narrow window; every editor terminal closed; ⌃⌘T with no terminal both ways; a Vietnamese relaunch.
struct TermTabModesCheck: Check {
    let id = "TT.modes"

    func run(_ context: CheckContext) async throws -> CheckOutcome {
        let driver = TermTabDriver(context: context)
        return try await driver.terminal.session(cleanup: {
            await driver.l2.t43.deletePref(Self.layoutKey)
            await driver.l2.t43.finishClean()
        }, { verdict in
            await driver.l2.t43.deletePref(Self.layoutKey) // TT.restore leaves in-sync in Tabs mode.
            try await driver.terminal.openKite([FixtureContents.inSyncRepo])
            try await markTabs(driver)
            try await moveUpShowsSelected(driver, &verdict)
            try await newTabInStrip(driver, &verdict)
            try await moveWhileMaximized(driver, &verdict)
            try await narrowWindow(driver, &verdict)
            try await closeAllAndToggle(driver, &verdict)
            try await vietnamese(driver, &verdict)
        })
    }

    /// Three panel tabs, each printing AUTAB-<index>; the middle one selected.
    @MainActor
    private func markTabs(_ driver: TermTabDriver) async throws {
        while driver.panelPills().count < Self.tabs {
            try await driver.terminal.newTab()
        }
        for index in 0 ..< Self.tabs {
            try await driver.l2.t43.select(index)
            try await driver.workspace.run("echo AUTAB-$((\(index)+0))")
            _ = try await driver.workspace.waitForText { $0.contains("AUTAB-\(index)") }
        }
        try await driver.l2.t43.select(1)
    }

    @MainActor
    private func moveUpShowsSelected(_ driver: TermTabDriver, _ verdict: inout TerminalVerdict) async throws {
        try await driver.pressMove()
        let up = try await driver.waitForPlacement(top: Self.tabs, panel: 0)
        verdict.require(up, "⌃⌘T moves all three panel tabs into the editor strip", seen: driver.placement())
        let shown = try await driver.workspace.waitForText { $0.contains("AUTAB-1") }
        verdict.require(
            shown, "the selected (middle) terminal is the one shown after the move",
            seen: Self.markers(driver.workspace.terminalText)
        )
        verdict.require(!showsNoTerminal(driver), "no \"No terminal\" panel is left", seen: noTerminalSeen(driver))
        _ = await driver.context.screenshot()
    }

    @MainActor
    private func newTabInStrip(_ driver: TermTabDriver, _ verdict: inout TerminalVerdict) async throws {
        let pressed = try driver.pressButton(TerminalLabels.newTabButton, inEditorStrip: true)
        verdict.require(pressed, "the editor strip offers New Tab in tabs mode", seen: "\(pressed)")
        let four = try await driver.waitForPlacement(top: Self.tabs + 1, panel: 0)
        verdict.require(four, "New Tab opens a fourth terminal in the editor strip", seen: driver.placement())
    }

    /// Editor maximized, then ⌃⌘T: the four must land in a visible panel; panel maximized, then ⌃⌘T: in a visible
    /// editor area.
    @MainActor
    private func moveWhileMaximized(_ driver: TermTabDriver, _ verdict: inout TerminalVerdict) async throws {
        let all = Self.tabs + 1
        let maxed = try driver.pressButton(TermTabLabels.maximizeButton, inEditorStrip: true)
        _ = try await Waiter.until(timeout: Timing.termTabMoveWait) { !driver.showsSidebar() }
        verdict.note("editor strip Maximize pressed: \(maxed), sidebar shown: \(driver.showsSidebar())")
        try await driver.pressMove()
        let down = try await driver.waitForPlacement(top: 0, panel: all)
        verdict.require(
            down,
            "⌃⌘T from a maximized editor terminal shows all four in the panel",
            seen: driver.placement()
        )
        _ = await driver.context.screenshot()
        let panelMax = try driver.pressButton(TermTabLabels.maximizeButton)
        _ = try await Waiter.until(timeout: Timing.termTabMoveWait) { !driver.showsSidebar() }
        verdict.note("panel Maximize pressed: \(panelMax), sidebar shown: \(driver.showsSidebar())")
        try await driver.pressMove()
        let up = try await driver.waitForPlacement(top: all, panel: 0)
        verdict.require(up, "⌃⌘T from a maximized panel moves all four up", seen: driver.placement())
        let content = try await driver.waitForEditorAreaContent()
        verdict.require(content, "the editor area then shows a terminal", seen: content ? "terminal" : "empty state")
        _ = await driver.context.screenshot()
    }

    @MainActor
    private func narrowWindow(_ driver: TermTabDriver, _ verdict: inout TerminalVerdict) async throws {
        guard let window = driver.workspace.frontWindow else { return }
        let before = TerminalAX.frame(of: window)?.size ?? .zero
        let size = try await driver.terminal.resize(window, to: CGSize(width: Self.narrowWidth, height: before.height))
        verdict.note("narrow window: \(Int(size.width))×\(Int(size.height))")
        let buttons = [TerminalLabels.newTabButton, TermTabLabels.moveToPanelAction, TermTabLabels.maximizeButton]
        let missing = buttons.filter { driver.button($0, inEditorStrip: true) == nil }
        verdict.require(missing.isEmpty, "narrow: the strip keeps its terminal buttons", seen: "missing \(missing)")
        try await Waiter.pause(EditorTiming.drawSettle)
        let overflow = driver.editorOverflowButton()
        verdict.require(
            overflow != nil, "narrow: the strip shows its \"»\" overflow menu (D2)", seen: driver.placement()
        )
        let active = driver.activeEditorChipShown()
        verdict.require(
            active == true, "narrow: the active terminal chip stays in view (D2)", seen: "\(String(describing: active))"
        )
        _ = await driver.context.screenshot()
        try await driver.terminal.resize(window, to: before)
    }

    /// Every editor terminal closed by its chip's Close Tab action, then ⌃⌘T with none, both ways.
    @MainActor
    private func closeAllAndToggle(_ driver: TermTabDriver, _ verdict: inout TerminalVerdict) async throws {
        var guardCount = Self.tabs * 3
        while let chip = driver.editorTerminalTabs().first, guardCount > 0 {
            guardCount -= 1
            guard let action = chip.actionNames.first(where: { V1ActionName.matches($0, V1Labels.closeTabAction) })
            else { break }
            let before = driver.editorTerminalTabs().count
            try driver.context.gate.perform(action, on: chip)
            _ = try await Waiter.until(timeout: Timing.termTabMoveWait) {
                _ = try? driver.workspace.answerTerminateIfAsked() // A shell may ask; the check answers it.
                return driver.editorTerminalTabs().count < before
            }
        }
        verdict.require(driver.editorTerminalTabs().isEmpty, "every editor terminal closes", seen: driver.placement())
        let strip = driver.button(TerminalLabels.newTabButton, inEditorStrip: true) != nil
        verdict.note("tabs mode, no terminal: strip New Tab shown: \(strip), \(noTerminalSeen(driver))")
        let offered = try await Waiter.until(timeout: Timing.termTabMoveWait) {
            showsNoTerminal(driver) && !showsNoFile(driver) && driver.button(Self.newTerminal) != nil
        }
        verdict.require(
            offered, "tabs mode, no terminal: the editor area offers New Terminal, not \"No file open\" (D6)",
            seen: noTerminalSeen(driver)
        )
        _ = await driver.context.screenshot()
        try await driver.context.gate.send(KeyStroke(.t, [.control, .command]))
        let panel = try await Waiter.until(timeout: Timing.termTabMoveWait) {
            showsNoTerminal(driver) && showsNoFile(driver)
        }
        verdict.require(panel, "⌃⌘T with no terminal shows the panel (its empty state)", seen: noTerminalSeen(driver))
        _ = await driver.context.screenshot()
        try await driver.context.gate.send(KeyStroke(.t, [.control, .command]))
        let back = try await Waiter.until(timeout: Timing.termTabMoveWait) {
            !showsNoFile(driver) && showsNoTerminal(driver)
        }
        verdict.require(
            back, "⌃⌘T again: tabs mode, the editor area's terminal empty state", seen: noTerminalSeen(driver)
        )
        _ = await driver.context.screenshot()
    }

    /// Two terminals in tabs mode, relaunched in Vietnamese: the strip's buttons and tabs for a person to read.
    @MainActor
    private func vietnamese(_ driver: TermTabDriver, _ verdict: inout TerminalVerdict) async throws {
        _ = try driver.pressButton(TerminalLabels.newTabButton, inEditorStrip: true)
        _ = try driver.pressButton(TerminalLabels.newTabButton, inEditorStrip: true)
        _ = try await driver.waitForPlacement(top: 2, panel: 0)
        try await driver.workspace.quitCleanly()
        try await driver.context.relaunch(language: .vietnamese)
        // Not `waitUntilShown`: it reads the English tile label ("current project").
        _ = try await Waiter.until(timeout: Timing.termTabRestoreWait) { driver.workspace.frontWindow != nil }
        let back = try await driver.waitForPlacement(top: 2, panel: 0, timeout: Timing.termTabRestoreWait)
        verdict.note("Vietnamese relaunch: \(driver.placement()), restored as tabs: \(back)")
        try await Waiter.pause(EditorTiming.drawSettle)
        _ = await driver.context.screenshot()
        verdict.person("Vietnamese strip: labels fit, no clipped or English text (screenshot)")
    }

    @MainActor
    private func showsNoTerminal(_ driver: TermTabDriver) -> Bool {
        guard let window = driver.workspace.frontWindow else { return false }
        return [AXQuery(value: Self.noTerminal), AXQuery(label: Self.noTerminal), AXQuery(title: Self.noTerminal)]
            .contains { AXSearch.first($0, under: window) != nil }
    }

    @MainActor
    private func showsNoFile(_ driver: TermTabDriver) -> Bool {
        guard let window = driver.workspace.frontWindow else { return false }
        let title = TermTabLabels.editorEmptyTitle
        return [AXQuery(value: title), AXQuery(label: title)].contains { AXSearch.first($0, under: window) != nil }
    }

    @MainActor
    private func noTerminalSeen(_ driver: TermTabDriver) -> String {
        "\"\(Self.noTerminal)\" \(showsNoTerminal(driver) ? "shown" : "not shown"), "
            + "\"\(TermTabLabels.editorEmptyTitle)\" \(showsNoFile(driver) ? "shown" : "not shown"); "
            + driver.placement()
    }

    private static func markers(_ text: String) -> String {
        let found = (0 ..< tabs + 1).filter { text.contains("AUTAB-\($0)") }.map { "AUTAB-\($0)" }
        return found.isEmpty ? "no AUTAB marker in the shown terminal" : found.joined(separator: ", ")
    }

    private static let tabs = 3
    private static let layoutKey = TermTabLabels.layoutModePref
    private static let newTerminal = "New Terminal"
    private static let narrowWidth: CGFloat = 640
    private static let noTerminal = "No terminal"
}
