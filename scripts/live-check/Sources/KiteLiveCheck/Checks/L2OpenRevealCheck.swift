import Foundation
import LiveCheckCore

/// L2.sfo.reveal (ADR 2026-12-04-document-types, warm): `lc2/sfo/notes` open, then
/// `lc2/sfo/repo/src/app/config.json` handed over by path. Pass: the repository repo opens as its project and is shown
/// (title "config.json — repo"), the Welcome window stays hidden, and the tree reveals the file (src and app expanded,
/// config.json selected and in view).
struct L2OpenRevealCheck: Check {
    let id = "L2.sfo.reveal"

    func run(_ context: CheckContext) async throws -> CheckOutcome {
        let driver = L2FileDriver(context: context)
        let evidence = L2TermEvidence(context: context)
        return try await driver.terminal.session(cleanup: { await driver.finish() }, { verdict in
            try await driver.makeFixtures()
            try await driver.terminal.open(L2Fixtures.notesProject)
            let file = L2Fixtures.repoFile
            try await context.openWithCopy([driver.file(L2Fixtures.repoFileFolder, file)])
            let repo = TerminalDriver.name(of: L2Fixtures.repoProject)
            let shown = try await driver.waitForFile(file, in: repo)
            verdict.require(shown, "the repository repo opens with the file", seen: driver.title)
            verdict.require(!driver.welcomeShows, "the Welcome window stays hidden", seen: driver.welcomeState)
            _ = try await Waiter.until(timeout: Timing.l2FileOpenWait) {
                driver.revealProblem(of: file, below: L2Fixtures.repoFileAncestors) == nil
            }
            driver.requireRevealed(file, below: L2Fixtures.repoFileAncestors, in: &verdict)
            await verdict.note(evidence.record("after open -a with \(file)", driver.state([file])))
        })
    }
}
