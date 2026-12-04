import Foundation
import LiveCheckCore

/// L2.sfo.noWindow (FR-PRJ-11 case 3): every project closed first (no project window), then
/// `lc2/sfo/solo/solo.txt` handed over by path. Pass: its folder solo opens as a project (the only tile, shown) and
/// the file shows in an editor tab (title "solo.txt — solo", the fixture text). The refusal of a file in the home
/// folder, a volume root or `/` is the catalog's manual part (the agent never writes there).
struct L2OpenNoWindowCheck: Check {
    let id = "L2.sfo.noWindow"

    func run(_ context: CheckContext) async throws -> CheckOutcome {
        let driver = L2FileDriver(context: context)
        let evidence = L2TermEvidence(context: context)
        return try await driver.terminal.session(cleanup: { await driver.finish() }, { verdict in
            try await driver.makeFixtures()
            try await driver.terminal.workspace.closeAllProjects()
            let windows = driver.terminal.workspace.projectWindows.count
            verdict.require(windows == 0, "no project window before the open", seen: "\(windows) project windows")
            let solo = TerminalDriver.name(of: L2Fixtures.soloFolder)
            let file = L2Fixtures.soloFile
            try await context.openWithCopy([driver.file(L2Fixtures.soloFolder, file)])
            let shown = try await driver.waitForFile(file, in: solo)
            verdict.require(shown, "the file's folder opens as a project with the file", seen: driver.title)
            verdict.require(!driver.welcomeShows, "the Welcome window stays hidden", seen: driver.welcomeState)
            let tiles = driver.tiles
            verdict.require(tiles == [solo], "solo is the only project", seen: tiles.joined(separator: ", "))
            let tabs = driver.editorTabs(among: [file])
            verdict.require(tabs == [file], "an editor tab \(file)", seen: tabs.joined(separator: ", "))
            let text = driver.editorText
            verdict.require(text == L2Fixtures.text(of: file), "the editor shows the file", seen: text.debugDescription)
            await verdict.note(evidence.record("after open -a with \(file)", driver.state([file])))
        })
    }
}
