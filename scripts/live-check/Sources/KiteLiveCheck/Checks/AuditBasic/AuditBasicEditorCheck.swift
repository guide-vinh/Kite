import ApplicationServices
import Foundation
import LiveCheckCore

/// AB.editor (AUDITBASIC, background mode): everyday editing in editor-sample/Sample.swift. Caret placed by AX (the
/// click's result), ⇧↓ / ⇧→ selection and → collapse through the command channel, Return keeps the indentation,
/// typing marks the tab dirty, Tab and Delete, Edit > Undo by AXPress, and a change on disk while the tab is dirty
/// never replaces the typed text. Every step records a screenshot and the window's texts.
struct AuditBasicEditorCheck: Check {
    let id = "AB.editor"
    static let project = FixtureContents.editorSample
    static let file = FixtureContents.sampleSwiftFile

    func run(_ context: CheckContext) async throws -> CheckOutcome {
        let kit = AuditBasicSupport(context: context)
        let driver = kit.driver
        let fixtures = EditorFixtures(context: context)
        return try await driver.session([Self.project], restore: fixtures.restoreEditorSample) { verdict in
            try await driver.openEditor(Self.file, in: Self.project, expecting: FixtureContents.sampleSwift)
            kit.recordTexts(driver.projectWindow(Self.project), "Sample.swift opened (clean)")
            try await selection(kit, &verdict)
            try await typing(kit, &verdict)
            try await undo(kit, &verdict)
            try await diskChangeWhileDirty(kit, &verdict)
        }
    }

    @MainActor
    private func lineStart(_ line: Int, _ kit: AuditBasicSupport) throws -> NSRange {
        let text = try kit.driver.text(in: Self.project)
        guard let range = EditorTextLines.range(ofLine: line, in: text) else {
            throw EditorCheckError.notFound("line \(line + 1)")
        }
        return range
    }

    @MainActor
    private func selection(_ kit: AuditBasicSupport, _ verdict: inout EditorVerdict) async throws {
        let driver = kit.driver
        let line1 = try lineStart(1, kit)
        try driver.placeCaret(line1.location + 4, in: Self.project)
        try await kit.pause()
        await kit.shot("caret on line 2 (placed by AX)")
        let line5 = try lineStart(5, kit)
        try driver.placeCaret(line5.location + 8, in: Self.project)
        try await kit.pause()
        await kit.shot("caret moved to line 6: one current-line band only (line 2's band gone)")
        try await driver.gate.send(KeyStroke(.downArrow, [.shift]))
        try await driver.gate.send(KeyStroke(.rightArrow, [.shift]))
        try await kit.pause()
        let selected = try driver.caret(in: Self.project)
        verdict.expect((selected?.length ?? 0) > 0, "⇧↓ ⇧→ select text (selection \(String(describing: selected)))")
        await kit.shot("keyboard selection line 6 → 7")
        try await driver.gate.send(KeyStroke(.rightArrow))
        try await kit.pause()
        let collapsed = try driver.caret(in: Self.project)
        verdict.expect(collapsed?.length == 0, "→ collapses the selection (now \(String(describing: collapsed)))")
        await kit.shot("selection collapsed: no selection tint left behind")
    }

    @MainActor
    private func typing(_ kit: AuditBasicSupport, _ verdict: inout EditorVerdict) async throws {
        let driver = kit.driver
        let line5 = try lineStart(5, kit)
        let before = try driver.text(in: Self.project)
        try driver.placeCaret(line5.location + line5.length, in: Self.project)
        try await driver.gate.send(KeyStroke(.returnKey))
        _ = try await driver.waitForText(in: Self.project) { $0 != before }
        let afterReturn = try driver.text(in: Self.project)
        context(kit).log("after Return (keyCode 36): length \(before.utf16.count) → \(afterReturn.utf16.count)")
        if afterReturn == before {
            try await driver.gate.type("\r")
            try await kit.pause()
            try context(kit).log("after typed \\r (keyCode 0): length → \(driver.text(in: Self.project).utf16.count)")
            try await driver.gate.send(KeyStroke(.returnKey))
            try await kit.pause()
            try context(kit).log("second Return (keyCode 36): length → \(driver.text(in: Self.project).utf16.count)")
            context(kit)
                .log("focused: \(driver.app.focusedElement?.role ?? "-") \(driver.app.focusedElement?.label ?? "-")")
        }
        let newLine = EditorTextLines.range(ofLine: 6, in: afterReturn)
            .map { (afterReturn as NSString).substring(with: $0) }
        verdict.expect(
            newLine == "        ",
            "Return after an 8-space line indents the new line by 8 (got \(String(reflecting: newLine)))"
        )
        _ = try await driver.type("abc", in: Self.project) { $0.contains("        abc") }
        let typed = try driver.text(in: Self.project)
        verdict.expect(typed.contains("        abc\n"), "typed abc lands on the new line")
        kit.recordTexts(driver.projectWindow(Self.project), "typed: tab should show unsaved")
        context(kit).log("window title after typing: \(driver.windowTitle(Self.project))")
        await kit.shot("after typing: dirty mark on the tab, gutter numbers follow the new line")
        try await tabThenDelete(after: typed, kit, &verdict)
    }

    /// Tab after the typed text, then Delete: what each does is noted, not judged.
    @MainActor
    private func tabThenDelete(
        after typed: String, _ kit: AuditBasicSupport, _ verdict: inout EditorVerdict
    ) async throws {
        let driver = kit.driver
        try await driver.gate.send(KeyStroke(.tab))
        try await kit.pause()
        let tabbed = try driver.text(in: Self.project)
        let inserted = tabbed.dropFirst(tabbed.commonPrefix(with: typed).count)
        let grown = tabbed.utf16.count - typed.utf16.count
        verdict.note("Tab after abc: text grew by \(grown) UTF-16 units \(String(reflecting: inserted.prefix(12)))")
        try await driver.gate.send(KeyStroke(.delete))
        try await kit.pause()
        let length = try driver.text(in: Self.project).utf16.count
        verdict.note("Delete after Tab: length \(length) (typed \(typed.utf16.count))")
    }

    @MainActor
    private func undo(_ kit: AuditBasicSupport, _ verdict: inout EditorVerdict) async throws {
        let driver = kit.driver
        let titles = AXSearch.menuTitles(path: [EditorLabels.editMenu], in: driver.app)
        context(kit).log("Edit menu: \(titles.joined(separator: " | "))")
        guard let undo = titles.first(where: { $0.hasPrefix(EditorLabels.undo) }) else {
            verdict.note("no Undo item in the Edit menu")
            return
        }
        let before = try driver.text(in: Self.project)
        do {
            try await driver.gate.send(KeyStroke(.z, [.command]))
        } catch {
            verdict.note("⌘Z through the command channel: \(error.localizedDescription)")
        }
        do {
            try driver.gate.pressMenuItem([EditorLabels.editMenu, undo])
            try await kit.pause()
            let after = try driver.text(in: Self.project)
            verdict.expect(after != before, "Edit > \(undo) (AXPress) changes the text")
        } catch let InputGateError.needsIdle(reason) {
            verdict.note("Edit > Undo not run: \(reason)")
        }
    }

    @MainActor
    private func diskChangeWhileDirty(_ kit: AuditBasicSupport, _ verdict: inout EditorVerdict) async throws {
        let driver = kit.driver
        try await driver.gate.send(KeyStroke(.end, []))
        _ = try await driver.type("Z", in: Self.project) { $0.contains("Z") }
        let mine = try driver.text(in: Self.project)
        try kit.write(FixtureContents.sampleSwift + "// changed outside\n", to: "\(Self.project)/\(Self.file)")
        try await kit.pause(.seconds(3))
        let shown = try driver.text(in: Self.project)
        verdict.expect(shown == mine, "a change on disk while the tab is dirty keeps the typed text")
        kit.recordTexts(driver.projectWindow(Self.project), "disk change while dirty: banner expected")
        await kit.shot("disk change while dirty: external-change banner")
    }

    @MainActor
    private func context(_ kit: AuditBasicSupport) -> CheckContext {
        kit.context
    }
}
