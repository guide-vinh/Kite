import ApplicationServices
import Foundation
import LiveCheckCore

/// IW.edit (IDLEWIN, classic mode, the copy frontmost): the AUDITBASIC editor cells with no background route. A real
/// click with the real pointer (`pointerClick`: AppKit's selection tracking reads the cursor, so a PID-posted click
/// lands where the cursor is) places the caret on the empty line 4; ⌘Z, ⌘C, ⌘V, Find, Go to Line, Save and Open
/// Quickly (Go to File) are sent as real key events, each key read from its menu item; ⇧⇧ is two real shift taps. In
/// background mode the
/// click is the first input and is refused "needs idle".
struct IdleEditCheck: Check {
    let id = "IW.edit"
    static let project = FixtureContents.editorSample
    static let file = FixtureContents.sampleSwiftFile
    static let clickLine = 3
    static let goToLine = 6

    func run(_ context: CheckContext) async throws -> CheckOutcome {
        try await runOnMain(context)
    }

    @MainActor
    private func runOnMain(_ context: CheckContext) async throws -> CheckOutcome {
        let kit = IdleWindowSupport(context: context)
        let driver = EditorDriver(context: context)
        return try await driver.session(
            [Self.project],
            restore: EditorFixtures(context: context)
                .restoreEditorSample
        ) { verdict in
            try await driver.openEditor(Self.file, in: Self.project, expecting: FixtureContents.sampleSwift)
            try await kit.step("click", &verdict) { try await click(kit, driver, &$0) }
            try await kit.step("undo", &verdict) { try await undo(kit, driver, &$0) }
            try await kit.step("copy and paste", &verdict) { try await copyPaste(kit, driver, &$0) }
            try await kit.step("find", &verdict) { try await find(kit, driver, &$0) }
            try await kit.step("go to line", &verdict) { try await goToLine(kit, driver, &$0) }
            try await kit.step("save", &verdict) { try await save(kit, driver, &$0) }
            try await IdleSearchSteps(kit: kit, driver: driver, project: Self.project).run(&verdict)
        }
    }

    @MainActor
    private func line(_ index: Int, _ driver: EditorDriver) throws -> NSRange {
        guard let range = try EditorTextLines.range(ofLine: index, in: driver.text(in: Self.project)) else {
            throw EditorCheckError.notFound("line \(index + 1)")
        }
        return range
    }

    @MainActor
    private func click(_ kit: IdleWindowSupport, _ driver: EditorDriver, _ verdict: inout EditorVerdict) async throws {
        let target = try line(Self.clickLine, driver)
        // At least one character: an empty range at the start of an empty line gets the line above's bounds from
        // AppKit; the empty line's own line break has the line's bounds.
        let probe = NSRange(location: target.location, length: max(1, min(2, target.length)))
        guard let frame = try driver.frame(of: probe, in: Self.project), frame.height > 0
        else { throw EditorCheckError.notFound("frame of line \(Self.clickLine + 1)") }
        try driver.placeCaret(0, in: Self.project)
        let point = CGPoint(x: frame.minX + 1, y: frame.midY)
        kit.context.log("click on line \(Self.clickLine + 1) at \(point) (bounds \(frame))")
        try await driver.gate.pointerClick(at: point)
        let landed = try await Waiter.until(timeout: IdleWindowSupport.waitForUI) {
            let caret = try driver.caret(in: Self.project)
            return caret.map { NSLocationInRange(
                $0.location,
                NSRange(location: target.location, length: target.length + 1)
            ) } ?? false
        }
        verdict.expect(
            landed,
            try "a real click on line \(Self.clickLine + 1) puts the caret there (\(String(describing: driver.caret(in: Self.project))))"
        )
    }

    /// Presses the menu item's key until the text is `original` again (at most `tries` times).
    @MainActor
    private func undoBack(
        to original: String,
        _ kit: IdleWindowSupport,
        _ driver: EditorDriver,
        tries: Int = 4
    ) async throws -> Bool {
        let stroke = kit.key(of: EditorLabels.undo, prefix: true, fallback: KeyStroke(.z, [.command]))
        for _ in 0 ..< tries {
            try await driver.gate.sendReal(stroke, what: "Undo (\(stroke))")
            if try await driver.waitForText(in: Self.project, { $0 == original }) {
                return true
            }
        }
        return false
    }

    @MainActor
    private func undo(_ kit: IdleWindowSupport, _ driver: EditorDriver, _ verdict: inout EditorVerdict) async throws {
        let original = try driver.text(in: Self.project)
        _ = try await driver.type("qq", in: Self.project) { $0.contains("qq") }
        verdict.expect(try driver.text(in: Self.project) != original, "typing changes the text")
        await verdict.expect(try undoBack(to: original, kit, driver), "Undo's key (real event) gives the text back")
    }

    @MainActor
    private func copyPaste(
        _ kit: IdleWindowSupport,
        _ driver: EditorDriver,
        _ verdict: inout EditorVerdict
    ) async throws {
        let original = try driver.text(in: Self.project)
        let first = try line(0, driver)
        let wanted = (original as NSString).substring(with: first)
        try driver.placeCaret(first.location, length: first.length, in: Self.project)
        try await driver.gate.sendReal(kit.key(of: "Copy", fallback: KeyStroke(.c, [.command])), what: "Copy")
        try await Waiter.pause(.milliseconds(300))
        try driver.placeCaret(original.utf16.count, in: Self.project)
        // The copy's editor pastes from its own named pasteboard: Edit > Paste must be enabled by what Copy wrote
        // there, not by what the general pasteboard holds (empty on a fresh runner).
        let enabled = kit.menuItem(title: "Paste")?.isEnabled.map(String.init(describing:)) ?? "not found"
        try await driver.gate.sendReal(kit.key(of: "Paste", fallback: KeyStroke(.v, [.command])), what: "Paste")
        let pasted = try await driver.waitForText(in: Self.project) { $0.hasSuffix(wanted) && $0 != original }
        verdict.expect(
            pasted,
            "Copy's key on line 1, then Paste's key at the end: line 1 is pasted there (Edit > Paste enabled: \(enabled))"
        )
        await verdict.expect(try undoBack(to: original, kit, driver), "Undo removes the paste")
    }

    @MainActor
    private func find(_ kit: IdleWindowSupport, _ driver: EditorDriver, _ verdict: inout EditorVerdict) async throws {
        try driver.placeCaret(0, in: Self.project)
        try await driver.gate.sendReal(
            kit.key(of: EditorLabels.find, fallback: KeyStroke(.f, [.command])),
            what: "Find"
        )
        let moved = try await Waiter
            .until(timeout: IdleWindowSupport.waitForUI) { !driver.editorHasFocus(in: Self.project) }
        verdict.expect(moved, "Find's key moves the keyboard to a find field (focused: \(kit.focusedDescription()))")
        try await driver.gate.send(KeyStroke(.escape))
    }

    @MainActor
    private func goToLine(
        _ kit: IdleWindowSupport,
        _ driver: EditorDriver,
        _ verdict: inout EditorVerdict
    ) async throws {
        try driver.placeCaret(0, in: Self.project)
        try await driver.gate.sendReal(
            kit.key(of: "Go to Line…", fallback: KeyStroke(.l, [.command])),
            what: "Go to Line"
        )
        let opened = try await Waiter
            .until(timeout: IdleWindowSupport.waitForUI) { !driver.editorHasFocus(in: Self.project) }
        verdict.expect(opened, "Go to Line's key opens its field (focused: \(kit.focusedDescription()))")
        try await driver.gate.type("\(Self.goToLine)")
        try await driver.gate.send(KeyStroke(.returnKey))
        let target = try line(Self.goToLine - 1, driver)
        let moved = try await Waiter.until(timeout: IdleWindowSupport.waitForUI) {
            try driver.caret(in: Self.project).map { NSLocationInRange(
                $0.location,
                NSRange(location: target.location, length: target.length + 1)
            ) } ?? false
        }
        verdict.expect(
            moved,
            try "\(Self.goToLine) and Return put the caret on line \(Self.goToLine) (\(String(describing: driver.caret(in: Self.project))))"
        )
    }

    @MainActor
    private func save(_ kit: IdleWindowSupport, _ driver: EditorDriver, _ verdict: inout EditorVerdict) async throws {
        let url = kit.context.fixture("\(Self.project)/\(Self.file)")
        try driver.placeCaret(0, in: Self.project)
        _ = try await driver.type("// IWSAVE\n", in: Self.project) { $0.hasPrefix("// IWSAVE") }
        try await driver.gate.sendReal(
            kit.key(of: EditorLabels.save, fallback: KeyStroke(.s, [.command])),
            what: "Save"
        )
        let written = try await Waiter.until(timeout: IdleWindowSupport.waitForUI) {
            ((try? String(contentsOf: url, encoding: .utf8)) ?? "").hasPrefix("// IWSAVE") // try?: absent until saved.
        }
        verdict.expect(written, "Save's key writes the typed line to disk")
    }
}
