import Foundation
import LiveCheckCore

/// 43.5 (tab restore as step 43 built it, FR-TERM-18): in-sync (Kite engine), three tabs; tab n `cd`s into fixture
/// folder alpha / beta / gamma and prints `T43-old-n`; tab 1 is renamed "server"; tab 2 is selected. Quit (Terminate
/// answered if asked) and relaunch: the same three pills, tab 2 selected, tab 1 shows "server" (its rename field's
/// text, Escape), and each tab's terminal text lacks its old marker (fresh) while its shell prints the folder name it
/// is in. Then Settings > General > "Restore terminal tabs" off, quit, relaunch: one tab, its shell in the project
/// root (in-sync). The switch is put back on, the names cleared, the copy's tab record dropped.
struct T43RestoreTabsCheck: Check {
    let id = "43.5"

    func run(_ context: CheckContext) async throws -> CheckOutcome {
        let t43 = T43Driver(context: context)
        var switchedOff = false
        return try await t43.terminal.session(cleanup: {
            await t43.terminal.logging("switch back on, names cleared") {
                if switchedOff {
                    try await t43.setRestoreTabs(true)
                }
                try await t43.clearNames([T43Labels.customName])
            }
            await t43.finishClean()
            t43.removeFixture(T43Labels.foldersRoot)
        }, { verdict in
            try await t43.terminal.openKite([FixtureContents.inSyncRepo])
            try await prepareTabs(t43)
            try await relaunch(t43)
            try await checkRestored(t43, &verdict)
            _ = await context.screenshot()
            try await t43.setRestoreTabs(false)
            switchedOff = true
            try await relaunch(t43)
            let count = try t43.pills().count
            verdict.require(count == 1, "with the switch off: one tab after the relaunch", seen: "\(count) tabs")
            let inRoot = try await t43.showsFolder(FixtureContents.inSyncRepo)
            verdict.require(inRoot, "its shell is in the project root", seen: inRoot ? "in-sync" : "another folder")
        })
    }

    @MainActor
    private func prepareTabs(_ t43: T43Driver) async throws {
        while try t43.pills().count < Limits.t43TabCount {
            try await t43.terminal.newTab()
        }
        for (index, folder) in T43Labels.restoreFolders.enumerated() {
            let url = try t43.makeFolder("\(T43Labels.foldersRoot)/\(folder)")
            try await t43.select(index)
            try await t43.workspace.run("cd '\(url.path)'; printf 'T43-old-%s\\n' \(index + 1)")
            guard try await t43.workspace.waitForText({ $0.contains("T43-old-\(index + 1)") }) else {
                throw V1CheckError.timedOut("tab \(index + 1) printing its marker")
            }
        }
        try await t43.rename(0, to: T43Labels.customName)
        try await t43.select(Limits.t43SelectedTab)
    }

    /// Quits normally (it saves the tabs) and relaunches; waits for in-sync and for its tabs to settle.
    @MainActor
    private func relaunch(_ t43: T43Driver) async throws {
        try await t43.workspace.quitCleanly()
        try await t43.context.relaunch()
        try await t43.terminal.waitUntilShown(FixtureContents.inSyncRepo, what: "after the relaunch")
        _ = try await t43.workspace.waitForTerminal()
        try await Waiter.pause(Timing.stripSettle)
    }

    @MainActor
    private func checkRestored(_ t43: T43Driver, _ verdict: inout TerminalVerdict) async throws {
        _ = try await Waiter.until(timeout: Timing.t43RestoreWait) { try t43.pills().count >= Limits.t43TabCount }
        let count = try t43.pills().count
        verdict.require(count == Limits.t43TabCount, "the same three tabs come back", seen: "\(count) tabs")
        let selected = try t43.selectedIndex()
        verdict.require(
            selected == Limits.t43SelectedTab, "the second tab is selected",
            seen: selected.map { "tab \($0 + 1)" } ?? "none selected"
        )
        guard count == Limits.t43TabCount else { return }
        let name = try await t43.displayTitle(0)
        verdict.require(name == T43Labels.customName, "tab 1 keeps its name", seen: "\"\(name)\"")
        for (index, folder) in T43Labels.restoreFolders.enumerated() {
            try await t43.select(index)
            let old = t43.workspace.terminalText.contains("T43-old-\(index + 1)")
            verdict.require(!old, "tab \(index + 1) is fresh", seen: old ? "its old marker shows" : "no old output")
            let inFolder = try await t43.showsFolder(folder)
            verdict.require(inFolder, "tab \(index + 1)'s shell is in \(folder)", seen: inFolder ? folder : "not there")
        }
    }
}
