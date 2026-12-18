@testable import Kite
import Testing

/// HUBV2: `ledger.md` read into one line per project; ids split off, "none" is no decision, odd rows kept as text.
struct HubLedgerFileTests {
    private let file = HubLedgerFile.parse(HubDashboardFixtures.ledger)

    @Test func readsTasksStatusesAndDecisions() throws {
        let lighthouse = try #require(file.entry(for: "lighthouse"))
        #expect(lighthouse.taskID == "T-21")
        #expect(lighthouse.taskTitle == "Release 2.4")
        #expect(lighthouse.status == "running")
        #expect(lighthouse.lastReport == "2026-12-03 10:20 gate exit 0")
        #expect(lighthouse.decision == "Push 2.4 to main?")
        #expect(file.entry(for: "harbor")?.taskID == "T-22")
        #expect(file.entry(for: "harbor")?.taskTitle == "Parser port")
        #expect(file.entry(for: "harbor")?.decision == nil)
        #expect(file.entry(for: "orchard")?.taskID == nil)
        #expect(file.entry(for: "orchard")?.taskTitle == "CSV export")
        #expect(file.entry(for: "orchard")?.decision == nil)
    }

    @Test func rowsOfTheWrongShapeAreKeptAsText() {
        #expect(file.unreadRows == ["| broken row | only two |"])
        #expect(file.entries.count == 4)
    }

    @Test func aProjectsLastRowWins() {
        let parsed = HubLedgerFile.parse("""
        | project | task | status | last report | decisions waiting |
        |---|---|---|---|---|
        | a | T-1 old | done | | |
        | a | T-2 new | running | | |
        """)
        #expect(parsed.entry(for: "a")?.taskID == "T-2")
    }

    @Test func theEmptyTemplateHasNoEntries() {
        let parsed = HubLedgerFile
            .parse("| project | task | status | last report | decisions waiting |\n|---|---|---|---|---|\n")
        #expect(parsed == HubLedgerFile(entries: []))
        #expect(HubLedgerFile.parse("no table") == HubLedgerFile(entries: []))
    }

    @Test(arguments: ["", "-", "—", "none", "None.", "n/a", "không"])
    func noneWordsAreNoValue(word: String) {
        #expect(HubNoneValue.value(word) == nil)
    }
}
