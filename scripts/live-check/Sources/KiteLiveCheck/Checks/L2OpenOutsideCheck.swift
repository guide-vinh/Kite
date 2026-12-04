import Foundation
import LiveCheckCore

/// L2.sfo.outside (ADR 2026-12-04-document-types): `lc2/sfo/notes` open, then `lc2/sfo/loose/loose.txt` (a repository
/// no open project holds) handed over by path, as Finder's "Open With" does. Pass: loose opens as a project of its own
/// and is shown (title "loose.txt — loose", the fixture text in an editor tab), notes stays open and gets no tab.
struct L2OpenOutsideCheck: Check {
    let id = "L2.sfo.outside"

    func run(_ context: CheckContext) async throws -> CheckOutcome {
        let driver = L2FileDriver(context: context)
        let evidence = L2TermEvidence(context: context)
        return try await driver.terminal.session(cleanup: { await driver.finish() }, { verdict in
            try await driver.makeFixtures()
            let notes = TerminalDriver.name(of: L2Fixtures.notesProject)
            let loose = TerminalDriver.name(of: L2Fixtures.looseFolder)
            try await driver.terminal.open(L2Fixtures.notesProject)
            let file = L2Fixtures.looseFile
            try await context.openWithCopy([driver.file(L2Fixtures.looseFolder, file)])
            let shown = try await driver.waitForFile(file, in: loose)
            verdict.require(shown, "the file opens in its own project loose", seen: driver.title)
            verdict.require(!driver.welcomeShows, "the Welcome window stays hidden", seen: driver.welcomeState)
            let tabs = driver.editorTabs(among: [file])
            verdict.require(tabs == [file], "an editor tab \(file)", seen: tabs.joined(separator: ", "))
            let text = driver.editorText
            verdict.require(text == L2Fixtures.text(of: file), "the editor shows the file", seen: text.debugDescription)
            let tiles = driver.tiles
            verdict.require(
                Set(tiles) == [notes, loose], "notes stays open, loose is added", seen: tiles.joined(separator: ", ")
            )
            await verdict.note(evidence.record("after open -a with \(file)", driver.state([file])))
        })
    }
}
