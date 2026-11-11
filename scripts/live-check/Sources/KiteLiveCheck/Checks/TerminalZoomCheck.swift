import ApplicationServices
import Foundation
import LiveCheckCore

/// P: in-sync (Kite engine) with README.md open from the file tree. The terminal gets the focus, View > Bigger twice;
/// the editor gets the focus, View > Bigger once; then View > Smaller back in both. The sizes are read from the
/// copy's settings (`terminal.fontSize`, `editor.fontSize`; an editor size never stored follows the terminal size).
/// Pass: the terminal steps change only the terminal size, the editor step only the editor size, and both end at
/// their start sizes. The menu items are pressed by AXPress: ⌘+ is Bigger only in the Kite classic keymap (the
/// default JetBrains keymap binds ⌃⇧=), and the item is what both keys run (`ViewCommands`).
struct TerminalZoomCheck: Check {
    let id = "P"

    func run(_ context: CheckContext) async throws -> CheckOutcome {
        let driver = TerminalDriver(context: context)
        return try await driver.session { verdict in
            try await driver.openKite([FixtureContents.inSyncRepo])
            try await driver.openFromTree(FixtureContents.readmeFile)
            let start = try await sizes(driver)
            try await driver.workspace.focusTerminal()
            let terminal = try await zoom(driver, TerminalLabels.biggerMenu, Limits.terminalZoomSteps, from: start)
            verdict.require(
                terminal.terminal > start.terminal && terminal.editor == start.editor,
                "⌘+ twice in the terminal grows only the terminal text",
                seen: "editor/terminal \(start.editor)/\(start.terminal) → \(terminal.editor)/\(terminal.terminal)"
            )
            _ = await context.screenshot()
            try await focusEditor(driver)
            let editor = try await zoom(driver, TerminalLabels.biggerMenu, 1, from: terminal)
            verdict.require(
                editor.editor > terminal.editor && editor.terminal == terminal.terminal,
                "⌘+ in the editor grows only the editor text",
                seen: "→ \(editor.editor)/\(editor.terminal)"
            )
            let editorBack = try await zoom(driver, TerminalLabels.smallerMenu, 1, from: editor)
            try await driver.workspace.focusTerminal()
            let end = try await zoom(driver, TerminalLabels.smallerMenu, Limits.terminalZoomSteps, from: editorBack)
            verdict.require(
                end.editor == start.editor && end.terminal == start.terminal,
                "⌘- brings both back to their old sizes",
                seen: "→ \(end.editor)/\(end.terminal)"
            )
        }
    }

    private func sizes(_ driver: TerminalDriver) async throws -> (editor: Double, terminal: Double) {
        try await driver.prefs().codeFontSizes(defaultTerminal: Limits.terminalDefaultFontSize)
    }

    /// Presses a View menu item `times` times and waits until the settings show a change from `previous`.
    private func zoom(
        _ driver: TerminalDriver,
        _ item: [String],
        _ times: Int,
        from previous: (editor: Double, terminal: Double)
    ) async throws -> (editor: Double, terminal: Double) {
        for _ in 0 ..< times {
            try driver.context.gate.pressMenuItem(item)
            try await Waiter.pause(Timing.settleAfterInput)
        }
        let prefs = try await driver.waitForPrefs { prefs in
            let now = prefs.codeFontSizes(defaultTerminal: Limits.terminalDefaultFontSize)
            return now.editor != previous.editor || now.terminal != previous.terminal
        }
        return prefs.codeFontSizes(defaultTerminal: Limits.terminalDefaultFontSize)
    }

    /// The editor's text area ("Editor") gets the focus: AXFocused, else a PID-posted click at its centre.
    private func focusEditor(_ driver: TerminalDriver) async throws {
        let window = try driver.window()
        guard let editor = AXSearch.first(
            AXQuery(role: kAXTextAreaRole, label: TerminalLabels.editorTextArea),
            under: window
        ) else {
            throw V1CheckError.notFound("the editor's text area (\"\(TerminalLabels.editorTextArea)\")")
        }
        try? driver.context.gate.setAttribute(kAXFocusedAttribute, to: kCFBooleanTrue, on: editor)
        // try?: AXFocused may be refused; the focused element is checked next and a click is the fallback.
        let focused = try await Waiter.until(timeout: Timing.defaultWait) {
            driver.app.focusedElement.map { CFEqual($0.raw, editor.raw) } ?? false
        }
        if !focused, let frame = TerminalAX.frame(of: editor) {
            driver.context.log("editor focus: PID-posted click at the editor's centre (the real cursor does not move)")
            try await driver.context.gate.click(at: CGPoint(x: frame.midX, y: frame.midY))
        }
    }
}
