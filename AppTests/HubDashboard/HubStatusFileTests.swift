import Foundation
@testable import Kite
import Testing

/// HUBV2: a project's `docs/slp/STATUS.md` read from its `key: value` lines only.
struct HubStatusFileTests {
    @Test func readsBulletAndBoldKeys() {
        let file = HubStatusFile.parse(HubDashboardFixtures.status)
        #expect(file.state == "waiting-PO (push needs the user)")
        #expect(file.stateKind == .waitingForUser)
        #expect(file.doing == "Release 2.4: gate passed")
        #expect(file.next == "push main")
        #expect(file.decision == "Push 2.4 to main?")
        #expect(file.branch == "release/2.4")
        #expect(!file.isDirectActive)
    }

    @Test func readsALongFreeFormStatusLikeKitesOwn() {
        let file = HubStatusFile.parse("""
        # Kite Supervisor status

        - State: running. The PO gave the Supervisor full authority; decisions are logged
          in docs/decisions/YYYY-MM/.
        - Shipped 2026-11-29 to 2026-12-01:
          - AXSLOT: something.
        - Open queue:
          1. Live-check harness.
        - Decisions waiting on the PO: none.
        - Last update: 2026-12-02
        """)
        #expect(file.stateKind == .running)
        #expect(file.state?.hasSuffix("in docs/decisions/YYYY-MM/.") == true)
        #expect(file.decision == nil)
        #expect(file.doing == nil)
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "UTC") ?? .current
        let date = file.lastUpdateDate(calendar: calendar)
        #expect(date == calendar.date(from: DateComponents(year: 2026, month: 12, day: 2)))
    }

    @Test func theFirstLineOfAKeyWins() {
        let file = HubStatusFile.parse("state: blocked\nstate: idle\n")
        #expect(file.stateKind == .blocked)
    }

    @Test(arguments: [
        ("blocked: two tests fail", HubStatusState.blocked), ("waiting-PO", .waitingForUser),
        ("Running", .running), ("done", .idle), ("idle", .idle), ("", .other), ("thinking", .other),
    ])
    func stateWords(value: String, expected: HubStatusState) {
        #expect(HubStatusState(value) == expected)
    }

    @Test func directIsActiveUntilMarkedDone() {
        #expect(HubStatusFile.parse("direct: PO on the parser").isDirectActive)
        #expect(!HubStatusFile.parse("direct: parser (done)").isDirectActive)
        #expect(!HubStatusFile.parse("direct: -").isDirectActive)
    }

    @Test func lastUpdateWithTime() {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "UTC") ?? .current
        let file = HubStatusFile.parse("last update: 2026-12-03 10:20 after the gate")
        #expect(file.lastUpdateDate(calendar: calendar)
            == calendar.date(from: DateComponents(year: 2026, month: 12, day: 3, hour: 10, minute: 20)))
        #expect(HubStatusFile.parse("last update: yesterday").lastUpdateDate(calendar: calendar) == nil)
    }
}
