import Foundation
import LiveCheckCore

/// C: in-sync (Kite engine, so the terminal text is readable); Settings > General > AI Session gets the path of
/// `fixtures/bin/kite-stand-in` as the field's value (checked in the copy's settings, `terminal.aiSessionCommand`).
/// ⇧⌘T (posted to the copy) opens a new tab that prints "stand-in running" and then answers a marker command (back
/// at the shell); the sparkle button (AXPress) does the same. The File menu has "New AI Session" right after "New
/// Terminal Tab". The sparkle's short dim is sampled (its enabled state right after the press) and only reported:
/// the catalog says not seeing it is fine. Afterwards the field is cleared and the projects closed.
struct TerminalAISessionCheck: Check {
    let id = "C"

    func run(_ context: CheckContext) async throws -> CheckOutcome {
        let driver = TerminalDriver(context: context)
        return try await driver.session(cleanup: {
            await driver.logging("clearing the AI command") { try await driver.setAICommand("") }
        }, { verdict in
            try await driver.openKite([FixtureContents.inSyncRepo])
            let standIn = context.fixture("\(FixtureContents.binFolder)/\(FixtureContents.standIn)").path
            let route = try await driver.setAICommand(standIn)
            verdict.note("command field set by \(route) to the stand-in's path")
            let titles = AXSearch.menuTitles(path: [TerminalLabels.fileMenu], in: context.app)
            verdict.require(
                TerminalText.follows(TerminalLabels.newAISessionItem, TerminalLabels.newTerminalTabItem, in: titles),
                "File menu: New AI Session right after New Terminal Tab",
                seen: titles.filter { !$0.isEmpty }.joined(separator: ", ")
            )
            let count = try await driver.startAISession {
                try await context.gate.send(KeyStroke(.t, [.command, .shift]))
            }
            verdict.note("⇧⌘T: \(count) tabs")
            try await driver.standInRan(tag: "C-key", &verdict)
            _ = await context.screenshot()
            try await sparkleRun(driver, &verdict)
        })
    }

    private func sparkleRun(_ driver: TerminalDriver, _ verdict: inout TerminalVerdict) async throws {
        var dimmed = false
        let sparkle = try driver.sparkle()
        let count = try await driver.startAISession {
            try driver.context.gate.press(sparkle)
            dimmed = sparkle.isEnabled == false
        }
        verdict.note("sparkle: \(count) tabs; dim right after the press \(dimmed ? "seen" : "not seen (fine)")")
        try await driver.standInRan(tag: "C-sparkle", &verdict)
    }
}
