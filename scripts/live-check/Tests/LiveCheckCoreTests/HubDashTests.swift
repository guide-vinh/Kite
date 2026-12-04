import Foundation
import LiveCheckCore
import Testing

/// HUB.dash's fixture: the hub marker, the three projects with a STATUS file each, and the seeded preferences in
/// Kite's JSON form (URLs as strings, the coordinator's tag on the one restored tab).
struct HubDashTests {
    private let hub = URL(fileURLWithPath: "/tmp/kite-live-check/hub-dash/Hub", isDirectory: true)

    @Test func filesHoldTheHubAndEveryProject() {
        let files = HubDashFixture.files()
        #expect(files["Hub/.claude/skills/agent-tong/SKILL.md"] != nil)
        #expect(files["Hub/projects.md"]?.contains("| alder | alder-sup | ../alder | claude |") == true)
        #expect(files["Hub/ledger.md"]?.contains(HubDashFixture.decision) == true)
        for name in HubDashFixture.projects {
            #expect(files["\(name)/docs/slp/STATUS.md"]?.contains("- State: ") == true, "\(name)")
        }
        let paths = files.keys.joined(separator: " ")
        #expect(!paths.contains("codex"), "no fixture path names an agent's program")
    }

    @Test func openTabsRecordTagsOneSelectedCoordinatorTab() throws {
        let data = try HubDashFixture.openTabsJSON(hub: hub)
        let records = try #require(try JSONSerialization.jsonObject(with: data) as? [[String: Any]])
        #expect(records.count == 1)
        #expect(records.first?["project"] as? String == "file:///tmp/kite-live-check/hub-dash/Hub/")
        #expect(records.first?["version"] as? Int == 4 && records.first?["selectedIndex"] as? Int == 0)
        let tabs = try #require(records.first?["tabs"] as? [[String: Any]])
        #expect(tabs.count == 1 && tabs.first?["claudeSessionName"] as? String == "agent-tong")
    }

    @Test func hiddenHubsIsAListOfTheHubURL() throws {
        let data = try HubDashFixture.hiddenHubsJSON(hub: hub)
        #expect(try JSONSerialization
            .jsonObject(with: data) as? [String] == ["file:///tmp/kite-live-check/hub-dash/Hub/"])
    }

    /// The copy's settings store decodes every value from JSON data: the folder goes in as a JSON string.
    @Test func coordinatorFolderIsAJSONString() throws {
        let data = try HubDashFixture.coordinatorFolderJSON(hub: hub)
        #expect(try JSONDecoder().decode(String.self, from: data) == "/tmp/kite-live-check/hub-dash/Hub")
    }

    /// The echo of the draft and the stub's banner wrap in the narrow coordinator tab (live0110 fix run).
    @Test func theDraftIsReadAcrossSoftWraps() {
        let echo = "> About alder's decision “Merge the par\nser port now?”: \n"
        #expect(HubDashFixture.showsDraft(in: echo))
        #expect(!HubDashFixture.showsDraft(in: "> About alder's decision\n"))
        let banner = "✻ Claude Code (Kite live-check stub, not\nthe real tool)"
        #expect(HubDashFixture.contains(banner, ignoringWraps: AgentStubKind.claude.bannerMarker))
    }

    @Test func draftPartsAreTheDecisionAndItsProject() {
        #expect(HubDashFixture.draftParts == ["About alder's decision", "Merge the parser port now?"])
        #expect(HubDashFixture.seededKeys.count == 3)
    }
}
