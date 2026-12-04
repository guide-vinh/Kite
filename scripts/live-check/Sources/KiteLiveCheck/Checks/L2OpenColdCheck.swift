import Foundation
import LiveCheckCore

/// L2.sfo.cold (ADR 2026-12-04-document-types, cold): every project closed, the copy quit, then launched by
/// LaunchServices with `lc2/sfo/repo/src/app/config.json` (what `open -a <copy> <file>` does with the app not running).
/// Pass: the repository repo opens with the file (title "config.json — repo"), the Welcome window stays hidden, and the
/// tree reveals the file.
struct L2OpenColdCheck: Check {
    let id = "L2.sfo.cold"

    func run(_ context: CheckContext) async throws -> CheckOutcome {
        let driver = L2FileDriver(context: context)
        let evidence = L2TermEvidence(context: context)
        return try await driver.terminal.session(cleanup: { await driver.finish() }, { verdict in
            try await driver.makeFixtures()
            try await driver.terminal.workspace.closeAllProjects()
            let file = L2Fixtures.repoFile
            try await context.relaunch(opening: [driver.file(L2Fixtures.repoFileFolder, file)], activates: false)
            let repo = TerminalDriver.name(of: L2Fixtures.repoProject)
            let shown = try await driver.waitForFile(file, in: repo)
            verdict.require(shown, "the repository repo opens with the file at launch", seen: driver.title)
            verdict.require(!driver.welcomeShows, "the Welcome window stays hidden", seen: driver.welcomeState)
            let tiles = driver.tiles
            verdict.require(tiles == [repo], "repo is the only project", seen: tiles.joined(separator: ", "))
            _ = try await Waiter.until(timeout: Timing.l2FileOpenWait) {
                driver.revealProblem(of: file, below: L2Fixtures.repoFileAncestors) == nil
            }
            driver.requireRevealed(file, below: L2Fixtures.repoFileAncestors, in: &verdict)
            await verdict.note(evidence.record("after a launch with \(file)", driver.state([file])))
        })
    }
}
