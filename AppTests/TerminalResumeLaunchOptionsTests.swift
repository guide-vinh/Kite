import CoreKit
import Foundation
@testable import Kite
import Testing

/// RCRESUME (FR-TERM-108): a Claude tab remembers its session's `--remote-control [name]` and `--add-dir` folders, read
/// once per agent process, and its Resume types them again, leaving out folders that are gone.
@MainActor
struct TerminalResumeLaunchOptionsTests {
    private nonisolated static let id = "0b6f2c1e-4a1d-4c3e-9a51-7d2f3e8b9c10"
    private static let kept = URL(filePath: "/Volumes/Invented/Dự án", directoryHint: .isDirectory)
    private static let gone = URL(filePath: "/Volumes/Invented/gone", directoryHint: .isDirectory)
    private let fixture = TerminalTestFixture()

    private func restoredPanel(_ tabs: [TerminalTabRecord]) async -> TerminalTabsViewModel {
        let record = TerminalTabsRecord(project: fixture.projectRoot, tabs: tabs, selectedIndex: 0)
        fixture.settings.set([record], for: AppSettings.terminalOpenTabs)
        await fixture.loader.load()
        let viewModel = fixture.makeViewModel(memory: fixture.memory(existingFolders: [Self.kept]))
        await viewModel.activate()
        return viewModel
    }

    private var storedTabs: [TerminalTabRecord] {
        TerminalTabsRecord.record(
            for: fixture.projectRoot, in: fixture.settings.value(for: AppSettings.terminalOpenTabs)
        )?.tabs ?? []
    }

    @Test func theRecordGetsTheProcessesLaunchOptionsOncePerProcess() async throws {
        let viewModel = await restoredPanel([TerminalTabRecord(customName: nil, folder: nil)])
        let tab = try #require(viewModel.tabs.first)
        let session = try #require(fixture.session(of: tab))
        session.agentProcessResult = AgentProcessIdentity(pid: 7, startedAt: Date(), kind: .claude)
        viewModel.noteForegroundActivity([TerminalBusyTab(tabID: tab.id, title: "", processNames: ["claude"])])
        let reader = FakeAgentSessionFactsReader()
        reader.setFacts(AgentSessionFacts(sessionID: Self.id), pid: 7)
        let launch = AgentLaunchOptions(
            remoteControl: true, remoteControlName: "hub", additionalDirectories: [Self.kept]
        )
        let options = FakeAgentLaunchOptionsReader()
        options.set(launch, pid: 7)
        let feed = TerminalAgentFactsFeed(reader: reader, launchOptions: options, isWanted: { false })
        await viewModel.refreshAgentFacts(using: feed)
        await viewModel.refreshAgentFacts(using: feed)
        #expect(storedTabs.map(\.agent) == [TerminalAgentResume(kind: .claude, sessionID: Self.id, launch: launch)])
        #expect(storedTabs.first?.agentRemoteControl == true)
        #expect(storedTabs.first?.agentRemoteControlName == "hub")
        #expect(options.reads == 1, "the arguments of one process are read once")
        viewModel.terminateAll()
    }

    /// RCRESUME2: Remote Control turned on inside the session shows only in its pid file; once the id is known it is
    /// not read each round (G4, menu bar off) but right before the quit, and the file's session name is its name.
    @Test func remoteControlTurnedOnInsideTheSessionComesFromThePidFile() async throws {
        let viewModel = await restoredPanel([TerminalTabRecord(customName: nil, folder: nil)])
        let tab = try #require(viewModel.tabs.first)
        let session = try #require(fixture.session(of: tab))
        session.agentProcessResult = AgentProcessIdentity(pid: 8, startedAt: Date(), kind: .claude)
        viewModel.noteForegroundActivity([TerminalBusyTab(tabID: tab.id, title: "", processNames: ["claude"])])
        let reader = FakeAgentSessionFactsReader()
        reader.setFacts(AgentSessionFacts(sessionID: Self.id), pid: 8)
        let options = FakeAgentLaunchOptionsReader()
        options.set(AgentLaunchOptions(additionalDirectories: [Self.kept]), pid: 8)
        options.setSession(AgentSessionRemoteControl(isOn: false, name: "Hako"), pid: 8)
        let feed = TerminalAgentFactsFeed(reader: reader, launchOptions: options, isWanted: { false })
        await viewModel.refreshAgentFacts(using: feed)
        #expect(storedTabs.first?.agentRemoteControl != true, "not on yet")
        options.setSession(AgentSessionRemoteControl(isOn: true, name: "Hako"), pid: 8)
        await viewModel.refreshAgentFacts(using: feed)
        #expect(storedTabs.first?.agentRemoteControl != true, "the id is known: nothing is read each round")
        await viewModel.captureAgentLaunchOptions(using: feed)
        let launch = AgentLaunchOptions(
            remoteControl: true, remoteControlName: "Hako", additionalDirectories: [Self.kept]
        )
        #expect(storedTabs.map(\.agent) == [TerminalAgentResume(kind: .claude, sessionID: Self.id, launch: launch)])
        #expect(options.reads == 1, "the arguments of one process are still read once")
        viewModel.terminateAll()
    }

    @Test func resumeTypesRemoteControlAndTheFoldersStillThere() async throws {
        let launch = AgentLaunchOptions(
            remoteControl: true, remoteControlName: "Hako hub", additionalDirectories: [Self.kept, Self.gone]
        )
        let agent = TerminalAgentResume(kind: .claude, sessionID: Self.id, launch: launch)
        let viewModel = await restoredPanel([TerminalTabRecord(customName: nil, folder: nil, agent: agent)])
        let tab = try #require(viewModel.tabs.first)
        await viewModel.resume(tabID: tab.id)
        let line = "claude --resume \(Self.id) --remote-control 'Hako hub' --add-dir '/Volumes/Invented/Dự án'"
        #expect(fixture.session(of: tab)?.typedLines == [line])
        viewModel.terminateAll()
    }
}
