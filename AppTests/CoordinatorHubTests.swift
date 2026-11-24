import Foundation
@testable import Kite
import Testing

/// Step 52: the coordinator's line and the hub template's mapping.
struct CoordinatorHubTests {
    private static let hub = URL(filePath: "/work/Hub", directoryHint: .isDirectory)

    @Test func theSessionNameMatchesTheHubReadme() {
        #expect(CoordinatorHub.sessionName == "agent-tong")
    }

    @Test func everyProjectButTheHubIsAnAddedFolder() {
        let projects = [
            URL(filePath: "/work/Kite", directoryHint: .isDirectory),
            Self.hub,
            URL(filePath: "/work/My App", directoryHint: .isDirectory),
        ]
        #expect(
            CoordinatorHub.line(hub: Self.hub, openProjects: projects)
                == "claude --name agent-tong --add-dir /work/Kite --add-dir '/work/My App'"
        )
    }

    @Test func theHubIsLeftOutWhateverItsTrailingSlash() {
        let projects = [URL(filePath: "/work/Hub"), URL(filePath: "/work/Kite/")]
        #expect(
            CoordinatorHub.line(hub: URL(filePath: "/work/Hub/"), openProjects: projects)
                == "claude --name agent-tong --add-dir /work/Kite"
        )
    }

    @Test func onlyTheHubOpenMeansNoAddedFolder() {
        #expect(CoordinatorHub.line(hub: Self.hub, openProjects: [Self.hub]) == "claude --name agent-tong")
    }

    @Test func theTemplateFilesGoToTheirPlaces() {
        let destinations = HubTemplateFile.allCases.map(\.destinationPath)
        #expect(destinations == [
            "CLAUDE.md", ".claude/skills/agent-tong/SKILL.md", ".claude/settings.json", "projects.md", "ledger.md",
            "README.md",
        ])
        #expect(Set(HubTemplateFile.allCases.map(\.resourceName)).count == HubTemplateFile.allCases.count)
        #expect(
            HubTemplateFile.skill.destination(in: Self.hub).path(percentEncoded: false)
                == "/work/Hub/.claude/skills/agent-tong/SKILL.md"
        )
    }

    /// The app ships every template file; the settings deny Bash exactly as the Hub repo does, and the projects list
    /// names no project and no user folder.
    @Test func theBundleShipsTheTemplate() throws {
        let folder = try #require(Bundle.main.url(forResource: HubTemplateFile.resourceFolder, withExtension: nil))
        for file in HubTemplateFile.allCases {
            let url = folder.appending(path: file.resourceName)
            #expect(FileManager.default.fileExists(atPath: url.path(percentEncoded: false)), "\(file.resourceName)")
        }
        let settings = try String(contentsOf: folder.appending(path: "settings.json"), encoding: .utf8)
        #expect(settings == "{\n  \"permissions\": {\n    \"deny\": [\n      \"Bash\"\n    ]\n  }\n}\n")
        let projects = try String(contentsOf: folder.appending(path: "projects.md"), encoding: .utf8)
        #expect(!projects.contains("/Users/"))
        #expect(!projects.contains("Kite"))
        #expect(projects.contains("Tối đa project chạy cùng lúc"))
    }
}
