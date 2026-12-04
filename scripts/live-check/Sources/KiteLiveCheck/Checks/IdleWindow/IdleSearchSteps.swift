import ApplicationServices
import Foundation
import LiveCheckCore

/// IW.edit's last steps (IDLEWIN): ⇧⇧ opens Search Everywhere (two real shift taps), Esc closes it; Go to File's key
/// (the File menu's Open Quickly…, keymap action "Go to File") opens Search Everywhere on its Files tab, README.md
/// typed and Return open it.
@MainActor
struct IdleSearchSteps {
    let kit: IdleWindowSupport
    let driver: EditorDriver
    let project: String

    static let searchEverywhere = "Search Everywhere" // Search searchEverywhere.accessibility.field
    static let openQuickly = "Open Quickly" // Search search.menu.openQuickly ("Open Quickly…"), by prefix
    static let target = "README.md"

    func run(_ verdict: inout EditorVerdict) async throws {
        try await kit.step("search everywhere", &verdict) { try await searchEverywhere(&$0) }
        try await kit.step("go to file", &verdict) { try await goToFile(&$0) }
    }

    private func searchEverywhere(_ verdict: inout EditorVerdict) async throws {
        try await driver.gate.doubleShift()
        let shown = try await kit.waitForElement(named: Self.searchEverywhere)
        verdict.expect(shown, "⇧⇧ opens Search Everywhere (focused: \(kit.focusedDescription()))")
        try await driver.gate.send(KeyStroke(.escape))
        let closed = try await Waiter.until(timeout: IdleWindowSupport.waitForUI) {
            !kit.hasElement(named: Self.searchEverywhere)
        }
        verdict.expect(closed, "Esc closes Search Everywhere")
    }

    private func goToFile(_ verdict: inout EditorVerdict) async throws {
        let stroke = kit.key(of: Self.openQuickly, prefix: true, fallback: KeyStroke(.o, [.command, .shift]))
        try await driver.gate.sendReal(stroke, what: "Go to File (\(stroke))")
        let shown = try await kit.waitForElement(named: Self.searchEverywhere)
        verdict.expect(shown, "Go to File's key opens Search Everywhere (focused: \(kit.focusedDescription()))")
        guard shown else { return }
        try await driver.gate.type(Self.target)
        try await Waiter.pause(.seconds(1))
        try await driver.gate.send(KeyStroke(.returnKey))
        let opened = try await Waiter.until(timeout: IdleWindowSupport.waitForUI) {
            driver.windowTitle(project).hasPrefix(Self.target)
        }
        verdict.expect(opened, "\(Self.target) and Return open it (window: \(driver.windowTitle(project)))")
    }
}
