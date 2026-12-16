import CoreKit
import Foundation
@testable import Kite
import Testing

/// G4: version 4 of the tab record carries the AI session to resume; older records still decode, with none.
struct TerminalTabRecordResumeTests {
    private static let id = "0b6f2c1e-4a1d-4c3e-9a51-7d2f3e8b9c10"
    private static let project = URL(filePath: "/projects/kite", directoryHint: .isDirectory)

    @Test(arguments: [
        TerminalAgentResume(kind: .claude, sessionID: id), TerminalAgentResume(kind: .codex, sessionID: id),
        TerminalAgentResume(kind: .codex), nil,
    ])
    func theAgentRoundTrips(agent: TerminalAgentResume?) throws {
        let record = TerminalTabsRecord(
            project: Self.project,
            tabs: [TerminalTabRecord(customName: "api", folder: nil, claudeSessionName: "kite", agent: agent)],
            selectedIndex: 0
        )
        let decoded = try JSONDecoder().decode(TerminalTabsRecord.self, from: JSONEncoder().encode(record))
        #expect(decoded == record)
        #expect(decoded.version == 4)
        #expect(decoded.tabs.first?.agent == agent)
        #expect(decoded.tabs.first?.claudeSessionName == "kite")
    }

    @Test func aVersion3RecordDecodesWithNothingToResume() throws {
        let json = """
        [{"version":3,"project":"file:///projects/kite/",\
        "tabs":[{"customName":"logs","folder":null,"claudeSessionName":"kite"}],"selectedIndex":0}]
        """
        let records = try JSONDecoder().decode([TerminalTabsRecord].self, from: Data(json.utf8))
        let tab = try #require(records.first?.tabs.first)
        #expect(tab.customName == "logs")
        #expect(tab.claudeSessionName == "kite")
        #expect(tab.agentKind == nil)
        #expect(tab.agentSessionID == nil)
        #expect(tab.agent == nil)
        #expect(TerminalTabsRecord.readableVersions.contains(3))
    }

    @Test func aKindThisBuildDoesNotKnowOffersNothingAndStillDecodes() throws {
        let json = """
        {"customName":null,"folder":null,"agentKind":"some-later-agent","agentSessionID":"\(Self.id)"}
        """
        let tab = try JSONDecoder().decode(TerminalTabRecord.self, from: Data(json.utf8))
        #expect(tab.agentKind == "some-later-agent")
        #expect(tab.agent == nil)
    }

    @Test func theKindIsStoredByName() throws {
        let tab = TerminalTabRecord(customName: nil, folder: nil, agent: TerminalAgentResume(kind: .codex))
        let json = try #require(String(data: JSONEncoder().encode(tab), encoding: .utf8))
        #expect(json.contains(#""agentKind":"codex""#))
        #expect(TerminalAgentKind.allCases.map(\.rawValue) == ["claude", "codex"])
    }

    @Test func onlyAValidIDResumesBySession() {
        #expect(TerminalAgentResume(kind: .claude, sessionID: Self.id).resumesByID)
        #expect(!TerminalAgentResume(kind: .claude, sessionID: "c0de2").resumesByID)
        #expect(!TerminalAgentResume(kind: .claude).resumesByID)
        #expect(TerminalAgentResume(kind: .codex, sessionID: "bad id").line == "codex resume")
    }

    @Test func theLaunchOptionsRoundTrip() throws {
        let launch = AgentLaunchOptions(
            remoteControl: true, remoteControlName: "Hako hub",
            additionalDirectories: [URL(filePath: "/projects/Dự án", directoryHint: .isDirectory)]
        )
        let agent = TerminalAgentResume(kind: .claude, sessionID: Self.id, launch: launch)
        let record = TerminalTabsRecord(
            project: Self.project, tabs: [TerminalTabRecord(customName: nil, folder: nil, agent: agent)],
            selectedIndex: 0
        )
        let decoded = try JSONDecoder().decode(TerminalTabsRecord.self, from: JSONEncoder().encode(record))
        #expect(decoded.tabs.first?.agent == agent)
        #expect(decoded.version == 4)
    }

    @Test func aRecordWithoutTheLaunchOptionsResumesWithoutThem() throws {
        let json = """
        [{"version":4,"project":"file:///projects/kite/",\
        "tabs":[{"customName":null,"folder":null,"agentKind":"claude","agentSessionID":"\(Self.id)"}],\
        "selectedIndex":0}]
        """
        let records = try JSONDecoder().decode([TerminalTabsRecord].self, from: Data(json.utf8))
        let tab = try #require(records.first?.tabs.first)
        #expect(tab.agentRemoteControl == nil)
        #expect(tab.agentAdditionalDirectories == nil)
        #expect(tab.agent == TerminalAgentResume(kind: .claude, sessionID: Self.id))
        #expect(tab.agent?.line == "claude --resume \(Self.id)")
    }
}
