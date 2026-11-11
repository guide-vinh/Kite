import Foundation
import LiveCheckCore

/// 43.9: in-sync's README.md is edited (one changed file), then in-sync and ahead open (Kite engine). In in-sync
/// `sleep 2; printf '\a'` rings while ahead is shown: in-sync's collapsed tile must say "terminal bell rang" (value),
/// and its tooltip (`AXHelp`, readable without hovering) must list "1 uncommitted change" and "Terminal bell rang"
/// in that order. Then the copy is quit and relaunched with `-AppleLanguages (vi)` (this check only; it restores both
/// projects), and the same is asked in Vietnamese ("1 thay đổi chưa commit", "Chuông terminal đã reo"). Then quit and
/// relaunch in English. The expanded rows' and switcher rows' glyph tooltips are hidden from AX: the catalog's
/// manual part. README.md is put back, the projects closed.
struct T43TooltipsCheck: Check {
    let id = "43.9"

    func run(_ context: CheckContext) async throws -> CheckOutcome {
        let t43 = T43Driver(context: context)
        let readme = context.fixture("\(FixtureContents.inSyncRepo)/\(FixtureContents.notesFile)")
        var inVietnamese = false
        return try await t43.terminal.session(cleanup: {
            if inVietnamese {
                await t43.terminal.logging("back to English") { try await backToEnglish(t43) }
            }
            await t43.terminal.logging("putting README.md back") {
                try Data(FixtureContents.notesText.utf8).write(to: readme)
            }
            await t43.finishClean()
        }, { verdict in
            try Data((FixtureContents.notesText + FixtureContents.aheadAppend).utf8).write(to: readme)
            try await t43.terminal.openKite([FixtureContents.inSyncRepo, FixtureContents.aheadRepo])
            try await judge(T43RailReader(context: context, texts: T43RailTexts(.english)), "English", &verdict)
            try await T43RailReader(context: context, texts: T43RailTexts(.english)).quit()
            inVietnamese = true
            try await context.relaunch(language: .vietnamese)
            let vietnamese = T43RailReader(context: context, texts: T43RailTexts(.vietnamese))
            let restored = try await vietnamese.waitForTiles([FixtureContents.inSyncRepo, FixtureContents.aheadRepo])
            verdict.require(
                restored,
                "Vietnamese: both projects are back on the rail",
                seen: restored ? "in-sync, ahead" : "tiles missing (rail \"\(vietnamese.texts.rail)\")"
            )
            guard restored else { return }
            try await judge(vietnamese, "Vietnamese", &verdict)
            try await backToEnglish(t43)
            inVietnamese = false
        })
    }

    @MainActor
    private func judge(_ reader: T43RailReader, _ language: String, _ verdict: inout TerminalVerdict) async throws {
        let expected = reader.texts.expectedHelpLines(changes: Limits.t43ChangedFiles)
        let dirty = try await Waiter.until(timeout: Timing.t43DirtyWait) {
            T43RailTexts.helpHasLines(reader.tile(FixtureContents.inSyncRepo)?.help, [expected[0]])
        }
        verdict.require(
            dirty,
            "\(language): in-sync's tooltip says \"\(expected[0])\"",
            seen: reader.tile(FixtureContents.inSyncRepo)?.help ?? "no tooltip"
        )
        let (marked, help) = try await reader.ringBell(
            in: FixtureContents.inSyncRepo, showing: FixtureContents.aheadRepo
        )
        verdict.require(
            marked,
            "\(language): in-sync's tile has the bell mark",
            seen: reader.tile(FixtureContents.inSyncRepo)?.valueText ?? "no value"
        )
        let lines = help?.replacingOccurrences(of: "\n", with: " / ") ?? "no tooltip"
        verdict.require(
            T43RailTexts.helpHasLines(help, expected),
            "\(language): the tooltip lists \(expected)",
            seen: lines
        )
        _ = await reader.context.screenshot()
    }

    /// Quits the Vietnamese copy and relaunches it in English; waits for a project window again.
    @MainActor
    private func backToEnglish(_ t43: T43Driver) async throws {
        if t43.context.copyIsAlive {
            try await T43RailReader(context: t43.context, texts: T43RailTexts(.vietnamese)).quit()
        }
        try await t43.context.relaunch()
        _ = try await Waiter.until(timeout: Timing.projectOpenTimeout) { !t43.workspace.projectWindows.isEmpty }
    }
}
