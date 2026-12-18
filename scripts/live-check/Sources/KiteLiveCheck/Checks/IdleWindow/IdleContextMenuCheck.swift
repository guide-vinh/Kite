import ApplicationServices
import Foundation
import LiveCheckCore

/// IW.ctx (IDLEWIN, classic mode): the file tree's context menu (a real right click on the row, refused "needs idle" in
/// background mode as it pops over the person's screen). iw-tree holds a.txt: the menu lists New File…, Rename…, Move
/// to Trash and Copy Path (listed only: the harness never reads the pasteboard); New File…, Rename… and Move to Trash
/// (answered Cancel) do what they say on disk.
struct IdleContextMenuCheck: Check {
    let id = "IW.ctx"
    static let project = "iw-tree"
    static let first = "a.txt"
    static let created = "b.txt"
    static let renamed = "c.txt"
    static let items = ["New File…", "Rename…", "Move to Trash", "Copy Path"] // Workspace contextMenu.*
    static let cancel = "Cancel"

    func run(_ context: CheckContext) async throws -> CheckOutcome {
        try await runOnMain(context)
    }

    @MainActor
    private func runOnMain(_ context: CheckContext) async throws -> CheckOutcome {
        let kit = IdleWindowSupport(context: context)
        let files = AuditBasicSupport(context: context)
        let driver = EditorDriver(context: context)
        let restore = {
            try files.write("iw\n", to: "\(Self.project)/\(Self.first)")
            files.remove("\(Self.project)/\(Self.created)")
            files.remove("\(Self.project)/\(Self.renamed)")
        }
        return try await driver.session([Self.project], restore: restore) { verdict in
            try await kit.step("menu", &verdict) { try await menu(kit, driver, &$0) }
            try await kit.step("New File", &verdict) { try await newFile(kit, driver, files, &$0) }
            try await kit.step("Rename", &verdict) { try await rename(kit, driver, files, &$0) }
            try await kit.step("Move to Trash", &verdict) { try await trash(kit, driver, files, &$0) }
        }
    }

    /// A real right click (right mouse down and up with the real pointer) in the middle of `row`, as a person opens
    /// its context menu. The tree's rows take their menu from the list (`contextMenu(forSelectionType:)`), which
    /// AXShowMenu on a row does not reach (AXError -25206).
    @MainActor
    private func rightClick(_ row: AXElement, named name: String, _ driver: EditorDriver) async throws {
        guard let frame = EditorAX.frame(row) else { throw EditorCheckError.notFound("frame of row \(name)") }
        try await driver.gate.pointerClick(at: CGPoint(x: frame.midX, y: frame.midY), button: .right)
    }

    /// Opens `row`'s context menu and presses `title`; returns the menu's titles.
    @MainActor
    @discardableResult
    private func choose(_ title: String, on row: String, _ kit: IdleWindowSupport, _ driver: EditorDriver) async throws
        -> [String]
    {
        let element = try await driver.waitForRow(named: row, in: Self.project)
        try await rightClick(element, named: row, driver)
        guard let menu = try await kit.openContextMenu()
        else { throw EditorCheckError.notFound("context menu of \(row)") }
        let titles = menu.children.compactMap(\.title)
        kit.context.log("context menu of \(row): \(titles.joined(separator: " | "))")
        guard let item = menu.children.first(where: { $0.title == title }) else {
            try await driver.gate.send(KeyStroke(.escape))
            throw EditorCheckError.notFound("\(title) in the context menu of \(row)")
        }
        do {
            try driver.gate.press(item)
        } catch let InputGateError.accessibilityFailed(action, code) {
            // The press closes the menu, so its item can be gone before Accessibility answers (hosted run 47380809655:
            // Move to Trash asked first, yet AXPress answered -25205). What the item did is what the step checks next.
            kit.context.log("\(action) on \(title) answered AXError \(code); its effect decides")
        }
        return titles
    }

    /// Opens a.txt's context menu, reads its items and closes it with Esc.
    @MainActor
    private func menu(_ kit: IdleWindowSupport, _ driver: EditorDriver, _ verdict: inout EditorVerdict) async throws {
        let element = try await driver.waitForRow(named: Self.first, in: Self.project)
        try await rightClick(element, named: Self.first, driver)
        let titles = try await kit.openContextMenu()?.children.compactMap(\.title) ?? []
        try await driver.gate.send(KeyStroke(.escape))
        verdict.expect(
            Set(Self.items).isSubset(of: titles),
            "the row's context menu lists \(Self.items.joined(separator: ", ")) (saw \(titles.joined(separator: " | ")))"
        )
    }

    /// Types `name` into the name field the action opened and presses Return.
    @MainActor
    private func enterName(_ name: String, _ kit: IdleWindowSupport, _ driver: EditorDriver) async throws {
        let field = try await Waiter.until(timeout: IdleWindowSupport.waitForUI) {
            [kAXTextFieldRole, "AXSearchField"].contains(kit.app.focusedElement?.role ?? "")
        }
        kit.context.log("name field: \(field) (focused: \(kit.focusedDescription()))")
        try await driver.gate.sendReal(KeyStroke(.a, [.command]), what: "Select All in the name field")
        try await driver.gate.type(name)
        try await driver.gate.send(KeyStroke(.returnKey))
    }

    @MainActor
    private func newFile(
        _ kit: IdleWindowSupport,
        _ driver: EditorDriver,
        _ files: AuditBasicSupport,
        _ verdict: inout EditorVerdict
    ) async throws {
        try await choose("New File…", on: Self.first, kit, driver)
        try await enterName(Self.created, kit, driver)
        let made = try await Waiter.until(timeout: IdleWindowSupport.waitForUI) {
            files.read("\(Self.project)/\(Self.created)") != nil
        }
        verdict.expect(made, "New File… with \(Self.created) makes the file on disk")
    }

    @MainActor
    private func rename(
        _ kit: IdleWindowSupport,
        _ driver: EditorDriver,
        _ files: AuditBasicSupport,
        _ verdict: inout EditorVerdict
    ) async throws {
        try await choose("Rename…", on: Self.created, kit, driver)
        try await enterName(Self.renamed, kit, driver)
        let moved = try await Waiter.until(timeout: IdleWindowSupport.waitForUI) {
            files.read("\(Self.project)/\(Self.renamed)") != nil && files.read("\(Self.project)/\(Self.created)") == nil
        }
        verdict.expect(moved, "Rename… to \(Self.renamed) renames it on disk")
    }

    @MainActor
    private func trash(
        _ kit: IdleWindowSupport,
        _ driver: EditorDriver,
        _ files: AuditBasicSupport,
        _ verdict: inout EditorVerdict
    ) async throws {
        try await choose("Move to Trash", on: Self.renamed, kit, driver)
        let asked = try await driver.answerIfAsked([Self.cancel])
        verdict.expect(asked != nil, "Move to Trash asks first")
        try await Waiter.pause(.seconds(1))
        verdict.expect(files.read("\(Self.project)/\(Self.renamed)") != nil, "Cancel keeps \(Self.renamed)")
    }
}
