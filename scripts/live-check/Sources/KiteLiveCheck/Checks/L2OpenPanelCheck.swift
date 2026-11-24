import ApplicationServices
import Foundation
import LiveCheckCore

/// L2.sfo.panel (FR-PRJ-11 acceptance 1): File > "Open File…" sits right after "Open Folder…" with ⌥⌘O (read from the
/// menu bar's AX tree, no menu opened). `lc2/sfo/notes` open; ⌥⌘O (posted to the PID) shows the copy's open panel
/// (NSOpenPanel, in the copy's process: a window with "Open" and the message "Choose files to open in the editor.");
/// its Cancel (AXPress) closes it and nothing opens. ⌥⌘O again, ⇧⌘G, the Go to field's `AXValue` = the path of
/// `notes/beta.txt`, Return, then "Open" (AXPress): beta.txt shows in notes.
struct L2OpenPanelCheck: Check {
    let id = "L2.sfo.panel"

    static let openFileKey = KeyStroke(.o, [.command, .option])
    static let openFileShortcut = "⌥⌘O"

    func run(_ context: CheckContext) async throws -> CheckOutcome {
        let driver = L2FileDriver(context: context)
        let evidence = L2TermEvidence(context: context)
        return try await driver.terminal.session(cleanup: { await driver.finish() }, { verdict in
            try driver.makeFixtures()
            let notes = TerminalDriver.name(of: L2Fixtures.notesProject)
            try await driver.terminal.open(L2Fixtures.notesProject)
            menuItem(context, &verdict)
            let panel = try await openPanel(driver, &verdict)
            await verdict.note(evidence.record("panel shown", TerminalAX.texts(under: panel)))
            guard let cancel = TerminalAX.button(L2Labels.panelCancel, under: panel)
                ?? AXSearch.first(AXQuery(role: kAXButtonRole, title: L2Labels.panelCancel), under: panel)
            else { throw V1CheckError.notFound("the open panel's \"\(L2Labels.panelCancel)\" button") }
            try context.gate.press(cancel)
            let closed = try await waitUntilGone(panel, context)
            try await Waiter.pause(Timing.l2NothingOpensSettle)
            let tabs = driver.editorTabs(among: L2Fixtures.notesFiles)
            verdict.require(closed, "Cancel closes the panel", seen: closed ? "closed" : "still shown")
            verdict.require(
                tabs.isEmpty && driver.title == notes,
                "Cancel opens nothing",
                seen: driver.state([]).joined(separator: "; ")
            )
            let file = L2Fixtures.notesFiles[1]
            let again = try await openPanel(driver, &verdict)
            try await choose(driver.file(L2Fixtures.notesProject, file), in: again, context)
            let shown = try await driver.waitForFile(file, in: notes)
            verdict.require(shown, "Open shows the chosen file in notes", seen: driver.title)
            await verdict.note(evidence.record("after Open", driver.state(L2Fixtures.notesFiles)))
        })
    }

    private func menuItem(_ context: CheckContext, _ verdict: inout TerminalVerdict) {
        let (placed, seen) = L2Menu.follows(
            L2Labels.openFileItem,
            L2Labels.openFolderItem,
            in: L2Labels.fileMenu,
            app: context.app
        )
        verdict.require(
            placed,
            "\"\(L2Labels.openFileItem)\" comes right after \"\(L2Labels.openFolderItem)\"",
            seen: seen
        )
        let item = AXSearch.menuItem(path: [L2Labels.fileMenu, L2Labels.openFileItem], in: context.app)
        let shortcut = item.flatMap(L2Menu.shortcut(of:))
        verdict.require(
            shortcut == Self.openFileShortcut,
            "its shortcut is \(Self.openFileShortcut)",
            seen: shortcut ?? "none"
        )
    }

    /// ⌥⌘O and the panel it shows (with the app's message).
    private func openPanel(_ driver: L2FileDriver, _ verdict: inout TerminalVerdict) async throws -> AXElement {
        let context = driver.context
        try await context.gate.send(Self.openFileKey)
        var panel: AXElement?
        let query = AXQuery(role: kAXButtonRole, title: L2Labels.openFilePrompt)
        _ = try await Waiter.until(timeout: Timing.l2PanelWait) {
            panel = TerminalAX.window(containing: query, in: context.app)
            return panel != nil
        }
        guard let panel else { throw V1CheckError.notFound("the open panel after ⌥⌘O (a window with \"Open\")") }
        let texts = TerminalAX.texts(under: panel)
        verdict.require(
            texts.contains(L2Labels.openFileMessage), "the panel asks for files",
            seen: texts.prefix(12).joined(separator: " | ")
        )
        return panel
    }

    /// ⇧⌘G, the file's path in the Go to field, Return, then the panel's Open (AXPress).
    private func choose(_ file: URL, in panel: AXElement, _ context: CheckContext) async throws {
        try await context.gate.send(KeyStroke(.g, [.command, .shift]))
        var field: AXElement?
        _ = try await Waiter.until(timeout: Timing.terminalUIWait) {
            field = context.app.focusedElement
                .flatMap { [kAXTextFieldRole, kAXComboBoxRole].contains($0.role) ? $0 : nil }
            return field != nil
        }
        guard let field else { throw V1CheckError.notFound("the open panel's Go to field (focused)") }
        try context.gate.setValue(file.path, on: field)
        try await Waiter.pause(Timing.settleAfterInput)
        try await context.gate.send(KeyStroke(.returnKey))
        try await Waiter.pause(Timing.settleAfterInput)
        guard let open = AXSearch.first(AXQuery(role: kAXButtonRole, title: L2Labels.openFilePrompt), under: panel)
        else { throw V1CheckError.notFound("the open panel's \"\(L2Labels.openFilePrompt)\" button") }
        try context.gate.press(open)
        _ = try await waitUntilGone(panel, context)
    }

    private func waitUntilGone(_ panel: AXElement, _ context: CheckContext) async throws -> Bool {
        try await Waiter.until(timeout: Timing.l2PanelWait) {
            !context.app.windows.contains { CFEqual($0.raw, panel.raw) }
        }
    }
}
