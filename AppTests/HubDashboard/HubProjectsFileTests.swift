import Foundation
@testable import Kite
import Testing

/// HUBV2: `projects.md` read into projects; nothing a hand edit wrote is dropped silently.
struct HubProjectsFileTests {
    private let file = HubProjectsFile.parse(
        HubDashboardFixtures.projects, hub: HubDashboardFixtures.hub, home: HubDashboardFixtures.home
    )

    @Test func readsEveryNamedProjectInOrder() {
        #expect(file.entries.map(\.name) == ["lighthouse", "harbor", "orchard"])
    }

    @Test func resolvesHomeAbsoluteAndRelativePaths() {
        #expect(file.entries[0].folder?.path(percentEncoded: false) == "/tmp/kite-tests/home/code/lighthouse/")
        #expect(file.entries[1].folder?.path(percentEncoded: false) == "/tmp/kite-tests/code/harbor/")
        #expect(file.entries[2].folder?.path(percentEncoded: false) == "/tmp/kite-tests/orchard/")
    }

    @Test func sessionNameDefaultsToTheFolderName() {
        #expect(file.entries.map(\.sessionName) == ["lighthouse", "harbor-sup", "orchard"])
    }

    @Test func blankRowsAreSkippedAndUnnamedRowsKeptAsText() {
        #expect(file.unreadRows == ["| | stray | ~/code/stray | | | |"])
    }

    @Test func aSecondRowOfTheSameProjectIsKeptAsText() {
        let text = "| project | path |\n|---|---|\n| a | /x |\n| a | /y |\n"
        let parsed = HubProjectsFile.parse(text, hub: HubDashboardFixtures.hub, home: HubDashboardFixtures.home)
        #expect(parsed.entries.map(\.name) == ["a"])
        #expect(parsed.unreadRows == ["| a | /y |"])
    }

    @Test func theTemplateHasNoProjects() {
        let template = """
        | project | session name | path | priority | deadline | notes |
        |---|---|---|---|---|---|
        | | | | | | |
        """
        let parsed = HubProjectsFile.parse(template, hub: HubDashboardFixtures.hub, home: HubDashboardFixtures.home)
        #expect(parsed == HubProjectsFile(entries: []))
    }

    @Test func anEmptyPathHasNoFolder() {
        let parsed = HubProjectsFile.parse(
            "| project | path |\n|---|---|\n| a | |\n", hub: HubDashboardFixtures.hub, home: HubDashboardFixtures.home
        )
        #expect(parsed.entries.first?.folder == nil)
        #expect(parsed.entries.first?.sessionName == "a")
    }
}
