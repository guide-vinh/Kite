import Foundation
import LiveCheckCore

/// L2.sfo.several (FR-PRJ-11 acceptance 3): `lc2/sfo/notes` open, then alpha.txt, beta.txt and gamma.txt handed over
/// in one open. Pass: three editor tabs in that order and the last one is shown (title "gamma.txt — notes", its text).
struct L2OpenSeveralCheck: Check {
    let id = "L2.sfo.several"

    func run(_ context: CheckContext) async throws -> CheckOutcome {
        let driver = L2FileDriver(context: context)
        let evidence = L2TermEvidence(context: context)
        return try await driver.terminal.session(cleanup: { await driver.finish() }, { verdict in
            try await driver.makeFixtures()
            let notes = TerminalDriver.name(of: L2Fixtures.notesProject)
            try await driver.terminal.open(L2Fixtures.notesProject)
            let files = L2Fixtures.notesFiles
            try await context.openWithCopy(files.map { driver.file(L2Fixtures.notesProject, $0) })
            let last = files[files.count - 1]
            let shown = try await driver.waitForFile(last, in: notes)
            verdict.require(shown, "the last file is the one shown", seen: driver.title)
            verdict.require(!driver.welcomeShows, "the Welcome window stays hidden", seen: driver.welcomeState)
            _ = try await Waiter.until(timeout: Timing.l2FileOpenWait) { driver.editorTabs(among: files) == files }
            let tabs = driver.editorTabs(among: files)
            verdict.require(tabs == files, "a tab per file, in order", seen: tabs.joined(separator: ", "))
            let text = driver.editorText
            verdict.require(text == L2Fixtures.text(of: last), "the editor shows \(last)", seen: text.debugDescription)
            await verdict.note(evidence.record("after open -a with \(files.count) files", driver.state(files)))
        })
    }
}
