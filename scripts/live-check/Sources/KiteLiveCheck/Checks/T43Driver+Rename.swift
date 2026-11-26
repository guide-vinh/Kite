import ApplicationServices
import Foundation
import LiveCheckCore

/// The pill's inline rename field (`TerminalTabRenameField`, FR-TERM-17), opened four ways: a PID-posted
/// double-click on the pill, its named action "Rename Tab…", its context menu (AXShowMenu) and File > Rename Terminal
/// Tab…. The field starts with the pill's display title (`TerminalTab.displayTitle`), which is how the checks read
/// what the pill shows: the pill's own AX label is the full session title (VoiceOver), not the shown text.
extension T43Driver {
    enum RenameRoute: String {
        case doubleClick = "a PID-posted double-click"
        case action = "the pill's \"Rename Tab…\" action"
        case contextMenu = "the context menu's \"Rename Tab…\""
        case fileMenu = "File > Rename Terminal Tab…"
    }

    /// The open rename field: the text field labelled "Tab name" in the front window, else the focused text field.
    func renameField() -> AXElement? {
        if let window = workspace.frontWindow,
           let field = AXSearch.first(AXQuery(role: kAXTextFieldRole, label: T43Labels.renameField), under: window)
        {
            return field
        }
        return context.app.focusedElement.flatMap { $0.role == kAXTextFieldRole ? $0 : nil }
    }

    /// Opens pill `index`'s rename field by `route` and waits for it with its text. `nil` when it did not open.
    func openRenameField(_ index: Int, by route: RenameRoute) async throws -> AXElement? {
        let pill = try pill(index)
        switch route {
        case .doubleClick:
            guard let frame = TerminalAX.frame(of: pill)
            else { throw V1CheckError.notFound("pill \(index + 1)'s frame") }
            let centre = CGPoint(x: frame.midX, y: frame.midY)
            try await context.gate.click(at: centre, clickCount: 1)
            try await context.gate.click(at: centre, clickCount: 2)
        case .action:
            guard let action = pill.actionNames.first(where: { V1ActionName.matches($0, T43Labels.renameTab) }) else {
                throw V1CheckError.notFound("the \"\(T43Labels.renameTab)\" action of pill \(index + 1)")
            }
            try context.gate.perform(action, on: pill)
        case .contextMenu:
            try await pressContextItem(of: pill)
        case .fileMenu:
            try await select(index)
            try context.gate.pressMenuItem(T43Labels.renameMenu)
        }
        var field: AXElement?
        _ = try await Waiter.until(timeout: Timing.t43FieldWait) {
            field = renameField()
            return field?.valueText?.isEmpty == false
        }
        return field
    }

    /// AXShowMenu on the pill, then AXPress on the menu's "Rename Tab…" item.
    private func pressContextItem(of pill: AXElement) async throws {
        try context.gate.showMenu(pill)
        var item: AXElement?
        let query = AXQuery(role: kAXMenuItemRole, title: T43Labels.renameTab)
        _ = try await Waiter.until(timeout: Timing.terminalUIWait) {
            item = AXSearch.first(query, under: pill) ?? AXSearch.first(query, under: context.app)
            return item != nil
        }
        guard let item else { throw V1CheckError.notFound("the context menu item \"\(T43Labels.renameTab)\"") }
        try context.gate.press(item)
    }

    /// Return (commit) or Escape (cancel) in the open field, then waits until it is gone.
    func closeField(commit: Bool) async throws {
        try await context.gate.send(KeyStroke(commit ? .returnKey : .escape))
        guard try await Waiter.until(timeout: Timing.t43FieldWait, { renameField() == nil }) else {
            throw V1CheckError.timedOut("the rename field closed after \(commit ? "Return" : "Escape")")
        }
    }

    /// What pill `index` shows: its rename field's starting text (opened by the action, then Escape: nothing changes).
    func displayTitle(_ index: Int) async throws -> String {
        guard let field = try await openRenameField(index, by: .action), let text = field.valueText else {
            throw V1CheckError.notFound("pill \(index + 1)'s rename field (to read its display title)")
        }
        try await closeField(commit: false)
        return text
    }

    /// Gives pill `index` the name `name` (empty: back to the automatic title) through `route`: the field's whole
    /// text is replaced by typed keys (⌘A, then the name or Delete), then Return.
    func rename(_ index: Int, to name: String, by route: RenameRoute = .action) async throws {
        guard try await openRenameField(index, by: route) != nil else {
            throw V1CheckError.notFound("pill \(index + 1)'s rename field after \(route.rawValue)")
        }
        try await replaceFieldText(with: name)
        try await closeField(commit: true)
    }

    /// ⌘A in the open field, then the typed text (or Delete for an empty one). Never the pasteboard.
    func replaceFieldText(with text: String) async throws {
        try await context.gate.send(KeyStroke(.a, [.command]))
        if text.isEmpty {
            try await context.gate.send(KeyStroke(.delete))
        } else {
            try await context.gate.type(text)
        }
    }

    /// The field's whole text is selected (`AXSelectedTextRange` = 0 … length).
    func wholeTextSelected(_ field: AXElement) -> (Bool, String) {
        let length = (field.valueText ?? "").utf16.count
        guard let range = EditorAX.selectedRange(field) else { return (false, "no AXSelectedTextRange") }
        return (
            range.location == 0 && range.length == length,
            "selected \(range.location)+\(range.length) of \(length)"
        )
    }

    /// Clears every pill's custom name (cleanup; errors logged by the caller).
    func clearNames(_ names: Set<String>) async throws {
        for index in try pills().indices {
            let shown = try await displayTitle(index)
            if names.contains(shown) {
                try await rename(index, to: "")
            }
        }
    }
}
