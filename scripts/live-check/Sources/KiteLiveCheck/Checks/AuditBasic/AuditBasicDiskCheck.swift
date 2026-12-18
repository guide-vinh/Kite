import ApplicationServices
import Foundation
import LiveCheckCore

/// AB.disk (AUDITBASIC, background mode): files changed outside Kite. In the fresh repository ab-tree: a clean open
/// tab reloads a change on disk, a deleted open file is told; the tree shows files created, renamed and deleted on
/// disk (also with spaces and accents, also inside an expanded folder), the .gitignore'd file and its toggle; a file
/// over the editable limit (2 MB) opens read-only and refuses typing.
struct AuditBasicDiskCheck: Check {
    let id = "AB.disk"
    static let project = "ab-tree"
    static let text = "first line\nsecond line\n"
    static let bigName = "big.txt"

    func run(_ context: CheckContext) async throws -> CheckOutcome {
        let kit = AuditBasicSupport(context: context)
        try await kit.makeRepo(Self.project, files: [
            "notes.txt": Self.text, ".gitignore": "ignored.log\n", "nested/inner.txt": "inner\n",
        ])
        try kit.write("log\n", to: "\(Self.project)/ignored.log")
        try kit.write(Self.bigText(), to: "\(Self.project)/\(Self.bigName)")
        return try await kit.driver.session([Self.project], restore: {}) { verdict in
            let window = kit.driver.projectWindow(Self.project)
            kit.recordTexts(window, "ab-tree opened")
            _ = kit.outline(window, "ab-tree opened (tree, .gitignore toggle)")
            await kit.shot("ab-tree opened: ignored.log hidden or dimmed per the toggle")
            let ignoredShown = (try? kit.driver.row(named: "ignored.log", in: Self.project)) != nil
            verdict.note("ignored.log row shown at open: \(ignoredShown)")
            try await reload(kit, &verdict)
            try await tree(kit, &verdict)
            try await bigFile(kit, &verdict)
        }
    }

    @MainActor
    private func reload(_ kit: AuditBasicSupport, _ verdict: inout EditorVerdict) async throws {
        let driver = kit.driver
        try await driver.openEditor("notes.txt", in: Self.project, expecting: Self.text)
        let changed = Self.text + "third line from outside\n"
        try kit.write(changed, to: "\(Self.project)/notes.txt")
        let reloaded = try await Waiter.until(timeout: .seconds(6)) {
            driver.editor(in: Self.project)?.valueText == changed
        }
        verdict.expect(reloaded, "a clean tab reloads the file changed on disk within 6 s")
        kit.recordTexts(driver.projectWindow(Self.project), "clean tab, file changed on disk")
        await kit.shot("clean tab after the file changed on disk")
        kit.remove("\(Self.project)/notes.txt")
        try await kit.pause(.seconds(3))
        kit.recordTexts(driver.projectWindow(Self.project), "open file deleted on disk")
        await kit.shot("open file deleted on disk: tab and banner")
        try await saveRecreates(changed, kit, &verdict)
    }

    /// AUDITFIX 4: the deleted file's bar offers Save and Close; Save (AXPress) writes the editor's text again.
    @MainActor
    private func saveRecreates(_ text: String, _ kit: AuditBasicSupport, _ verdict: inout EditorVerdict) async throws {
        let window = kit.driver.projectWindow(Self.project)
        func button(_ name: String) -> AXElement? {
            window.flatMap { root in
                EditorAX.first(under: root) { $0.role == kAXButtonRole && [$0.title, $0.label].contains(name) }
            }
        }
        let save = button("Save")
        let close = button("Close")
        verdict.expect(save != nil && close != nil, "the deleted file's bar offers Save and Close")
        guard let save else {
            try kit.write(text, to: "\(Self.project)/notes.txt")
            return
        }
        try kit.driver.gate.press(save)
        let back = try await Waiter.until(timeout: .seconds(6)) { kit.read("\(Self.project)/notes.txt") == text }
        verdict.expect(back, "Save writes the deleted file again with the editor's text")
        try await kit.pause()
        kit.recordTexts(kit.driver.projectWindow(Self.project), "after Save on the deleted file")
        await kit.shot("deleted file saved again: the bar is gone")
    }

    @MainActor
    private func waitRow(_ name: String, _ kit: AuditBasicSupport, present: Bool) async throws -> Bool {
        try await Waiter.until(timeout: .seconds(6)) {
            ((try? kit.driver.row(named: name, in: Self.project)) != nil) == present
        }
    }

    @MainActor
    private func tree(_ kit: AuditBasicSupport, _ verdict: inout EditorVerdict) async throws {
        let created = "new file \u{00FC}.txt"
        try kit.write("x\n", to: "\(Self.project)/\(created)")
        await verdict.expect(try waitRow(created, kit, present: true), "a file created on disk shows in the tree")
        let renamed = "renamed \u{00E9} file.txt"
        try FileManager.default.moveItem(
            at: kit.context.fixture("\(Self.project)/\(created)"), to: kit.context.fixture("\(Self.project)/\(renamed)")
        )
        let newShown = try await waitRow(renamed, kit, present: true)
        let oldGone = try await waitRow(created, kit, present: false)
        verdict.expect(newShown && oldGone, "a rename on disk replaces the row (new \(newShown), old gone \(oldGone))")
        kit.remove("\(Self.project)/\(renamed)")
        await verdict.expect(try waitRow(renamed, kit, present: false), "a file deleted on disk leaves the tree")
        let folder = try kit.driver.row(named: "nested", in: Self.project)
        do {
            try kit.driver.gate.setAttribute(kAXDisclosingAttribute, to: kCFBooleanTrue, on: folder)
        } catch {
            if let button = EditorAX.first(under: folder, { ($0.label ?? "").hasPrefix("Expand") }) {
                try kit.driver.gate.press(button)
                verdict.note("expanded nested by its Expand folder button")
            }
            verdict.note("expanding nested by AXDisclosing refused: \(error.localizedDescription)")
        }
        let inner = try await waitRow("inner.txt", kit, present: true)
        verdict.expect(inner, "expanding nested shows inner.txt")
        try kit.write("y\n", to: "\(Self.project)/nested/second.txt")
        await verdict.expect(
            try waitRow("second.txt", kit, present: true),
            "a file created in an expanded folder shows"
        )
        await kit.shot("tree after the disk changes, nested expanded")
        do {
            try kit.driver.gate.setAttribute(kAXDisclosingAttribute, to: kCFBooleanFalse, on: folder)
            await verdict.expect(try waitRow("inner.txt", kit, present: false), "collapsing nested hides inner.txt")
        } catch {
            verdict.note("collapsing nested refused: \(error.localizedDescription)")
        }
    }

    @MainActor
    private func bigFile(_ kit: AuditBasicSupport, _ verdict: inout EditorVerdict) async throws {
        let driver = kit.driver
        try await driver.openFile(Self.bigName, in: Self.project)
        let shown = try await Waiter.until(timeout: .seconds(8)) {
            (driver.editor(in: Self.project)?.valueText?.utf16.count ?? 0) > 0
        }
        verdict.expect(shown, "the 2.5 MB file shows its text")
        kit.recordTexts(driver.projectWindow(Self.project), "big file opened: read-only notice expected")
        await kit.shot("big file: read-only notice")
        let before = driver.editor(in: Self.project)?.valueText?.utf16.count ?? 0
        if let editor = driver.editor(in: Self.project) {
            try driver.gate.setAttribute(kAXFocusedAttribute, to: kCFBooleanTrue, on: editor)
        }
        try await driver.gate.type("Q")
        try await kit.pause()
        let after = driver.editor(in: Self.project)?.valueText?.utf16.count ?? 0
        verdict.expect(after == before, "typing into the read-only big file changes nothing (\(before) → \(after))")
    }

    /// About 2.5 MB of numbered lines (over Limits.maxEditableFileSize, 2 MB).
    static func bigText() -> String {
        (1 ... 50000).map { "line \($0) of a file over the editable limit, text\n" }.joined()
    }
}
