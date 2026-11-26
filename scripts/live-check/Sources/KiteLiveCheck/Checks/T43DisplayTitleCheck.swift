import Foundation
import LiveCheckCore

/// 43.3: in-sync (Kite engine); `cd` into a fixture folder named Packages. When the login shell's own prompt hook
/// does not title the tab "<shell> — Packages" (the account's shell, from the user database), that title is set by
/// OSC 2 (`printf`, ASCII only) followed by a `sleep` that keeps the next prompt's hook from replacing it while it is
/// read, then ⌃C. Pass: the pill's tooltip (`AXHelp`, readable without hovering) is the full "<shell> — Packages" and
/// the pill shows "Packages" (its rename field's starting text, `TerminalTab.displayTitle`; Escape leaves it as is).
/// No tooltip in AX → that part is left for a person ("not observable by AX").
struct T43DisplayTitleCheck: Check {
    let id = "43.3"

    func run(_ context: CheckContext) async throws -> CheckOutcome {
        let t43 = T43Driver(context: context)
        let folder = "\(T43Labels.foldersRoot)/\(T43Labels.packagesFolder)"
        var holding = false
        return try await t43.terminal.session(cleanup: {
            if holding {
                await t43.terminal.logging("ending the title hold") { try await t43.workspace.interrupt() }
            }
            await t43.finishClean()
            t43.removeFixture(T43Labels.foldersRoot)
        }, { verdict in
            let url = try t43.makeFolder(folder)
            try await t43.terminal.openKite([FixtureContents.inSyncRepo])
            let full = T43TitleRule.shellTitle(shell: t43.shellName, folder: T43Labels.packagesFolder)
            try await t43.workspace.run("cd '\(url.path)'")
            var tooltip = try await t43.waitForTooltip(0) { $0 == full }
            if tooltip != full {
                verdict.note("the login shell titles the tab \"\(tooltip ?? "-")\", not \"\(full)\"; set by OSC 2")
                try await t43.workspace.run(
                    "\(T43TitleRule.oscCommand(title: full)); sleep \(Timing.t43TitleHoldArgument)"
                )
                holding = true
                tooltip = try await t43.waitForTooltip(0) { $0 == full }
            }
            judgeTooltip(tooltip, full: full, &verdict)
            let shown = try await t43.displayTitle(0)
            let expected = T43TitleRule.expectedDisplay(sessionTitle: full, shell: t43.shellName)
            verdict.require(shown == expected, "the pill shows \"\(expected)\"", seen: "\"\(shown)\"")
            _ = await context.screenshot()
        })
    }

    private func judgeTooltip(_ tooltip: String?, full: String, _ verdict: inout TerminalVerdict) {
        guard let tooltip else {
            verdict.person("the full title on hover: not observable by AX (the pill has no AXHelp); hover it")
            return
        }
        verdict.require(tooltip == full, "the tooltip is the full title \"\(full)\"", seen: "\"\(tooltip)\"")
    }
}
