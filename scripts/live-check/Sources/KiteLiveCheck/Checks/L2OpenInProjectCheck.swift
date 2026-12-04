import Foundation
import LiveCheckCore

/// L2.sfo.inProject (FR-PRJ-11 case 1): `lc2/sfo/notes` and `lc2/sfo/other` opened by path (other shown), then
/// `notes/alpha.txt` handed to the copy by its path. Pass: notes is the shown project (tile "current project"), the
/// title is "alpha.txt — notes", an editor tab alpha.txt shows the fixture text and alpha.txt's tree row is selected.
/// The Dock drop (same delegate path) is the catalog's manual part.
struct L2OpenInProjectCheck: Check {
    let id = "L2.sfo.inProject"

    func run(_ context: CheckContext) async throws -> CheckOutcome {
        let driver = L2FileDriver(context: context)
        let evidence = L2TermEvidence(context: context)
        return try await driver.terminal.session(cleanup: { await driver.finish() }, { verdict in
            try await driver.makeFixtures()
            let notes = TerminalDriver.name(of: L2Fixtures.notesProject)
            let other = TerminalDriver.name(of: L2Fixtures.otherProject)
            try await driver.terminal.open(L2Fixtures.notesProject)
            try await driver.terminal.open(L2Fixtures.otherProject)
            verdict.require(driver.terminal.shows(other), "other is shown before the open", seen: driver.title)
            let file = L2Fixtures.notesFiles[0]
            try await context.openWithCopy([driver.file(L2Fixtures.notesProject, file)])
            let shown = try await driver.waitForFile(file, in: notes)
            verdict.require(shown, "notes becomes the shown project with the file", seen: driver.title)
            verdict.require(!driver.welcomeShows, "the Welcome window stays hidden", seen: driver.welcomeState)
            let tabs = driver.editorTabs(among: L2Fixtures.notesFiles)
            verdict.require(tabs == [file], "one editor tab \(file)", seen: tabs.joined(separator: ", "))
            let text = driver.editorText
            verdict.require(text == L2Fixtures.text(of: file), "the editor shows the file", seen: text.debugDescription)
            let selected = driver.selectedTreeRows()
            verdict.require(
                selected.contains { $0.contains(file) },
                "the tree selection moves to the file",
                seen: selected.isEmpty ? "no row selected" : selected.joined(separator: " | ")
            )
            await verdict.note(evidence.record("after open -a with \(file)", driver.state(L2Fixtures.notesFiles)))
        })
    }
}
