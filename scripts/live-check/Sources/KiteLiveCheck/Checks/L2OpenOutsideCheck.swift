import Foundation
import LiveCheckCore

/// L2.sfo.outside (FR-PRJ-11 case 2): `lc2/sfo/notes` open, then `lc2/sfo/loose/loose.txt` (a folder no project
/// holds) handed over by path. Pass: it opens in notes as an editor tab (title "loose.txt — notes", the fixture text),
/// notes stays the only project, and the tree selection is what it was before the open.
struct L2OpenOutsideCheck: Check {
    let id = "L2.sfo.outside"

    func run(_ context: CheckContext) async throws -> CheckOutcome {
        let driver = L2FileDriver(context: context)
        let evidence = L2TermEvidence(context: context)
        return try await driver.terminal.session(cleanup: { await driver.finish() }, { verdict in
            try driver.makeFixtures()
            let notes = TerminalDriver.name(of: L2Fixtures.notesProject)
            try await driver.terminal.open(L2Fixtures.notesProject)
            let selectedBefore = driver.selectedTreeRows()
            let file = L2Fixtures.looseFile
            try await context.openWithCopy([driver.file(L2Fixtures.looseFolder, file)])
            let shown = try await driver.waitForFile(file, in: notes)
            verdict.require(shown, "the file opens in the shown project notes", seen: driver.title)
            let tabs = driver.editorTabs(among: [file])
            verdict.require(tabs == [file], "an editor tab \(file)", seen: tabs.joined(separator: ", "))
            let text = driver.editorText
            verdict.require(text == L2Fixtures.text(of: file), "the editor shows the file", seen: text.debugDescription)
            let tiles = driver.tiles
            verdict.require(tiles == [notes], "no project is added", seen: tiles.joined(separator: ", "))
            let selectedAfter = driver.selectedTreeRows()
            verdict.require(
                selectedAfter == selectedBefore,
                "the tree selection stays",
                seen: "before [\(selectedBefore.joined(separator: " | "))], after [\(selectedAfter.joined(separator: " | "))]"
            )
            await verdict.note(evidence.record("after open -a with \(file)", driver.state([file])))
        })
    }
}
