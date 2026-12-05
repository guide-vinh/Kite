import CoreKit
import Foundation
@testable import Kite
import Testing

/// Restore terminal tabs per project (FR-TERM-18), over fake sessions and an in-memory store: what is written on each
/// change, what a reopened project gets back, and the fallbacks (missing folder, limit, toggle off, unreadable cwd).
@MainActor
struct TerminalTabsRestoreTests {
    private let fixture = TerminalTestFixture()
    private static let server = URL(filePath: "/projects/kite/server", directoryHint: .isDirectory)
    private static let outside = URL(filePath: "/work/other place/Tiếng Việt", directoryHint: .isDirectory)
    private static let gone = URL(filePath: "/projects/kite/removed", directoryHint: .isDirectory)

    private var stored: TerminalTabsRecord? {
        TerminalTabsRecord.record(
            for: fixture.projectRoot, in: fixture.settings.value(for: AppSettings.terminalOpenTabs)
        )
    }

    private func remember(_ tabs: [TerminalTabRecord], selected: Int?) {
        let record = TerminalTabsRecord(project: fixture.projectRoot, tabs: tabs, selectedIndex: selected)
        fixture.settings.set([record], for: AppSettings.terminalOpenTabs)
    }

    /// An activated panel that remembers its tabs, the given folders existing.
    private func openPanel(existing: Set<URL> = [server, outside]) async -> TerminalTabsViewModel {
        await fixture.loader.load()
        let viewModel = fixture.makeViewModel(memory: fixture.memory(existingFolders: existing))
        await viewModel.activate()
        return viewModel
    }

    @Test func recordRoundTripsThroughJSON() throws {
        let record = TerminalTabsRecord(
            project: fixture.projectRoot,
            tabs: [
                TerminalTabRecord(customName: "máy chủ 🚀", folder: Self.outside),
                TerminalTabRecord(customName: nil, folder: nil),
            ],
            selectedIndex: 1
        )
        let decoded = try JSONDecoder().decode([TerminalTabsRecord].self, from: JSONEncoder().encode([record]))
        #expect(decoded == [record])
        #expect(record.version == TerminalTabsRecord.currentVersion)
        #expect(AppSettings.terminalOpenTabs.name == "terminal.openTabs")
        #expect(AppSettings.terminalOpenTabs.defaultValue.isEmpty)
        #expect(AppSettings.restoresTerminalTabs.name == "terminal.restoresTabs")
        #expect(AppSettings.restoresTerminalTabs.defaultValue)
    }

    @Test func everyChangeIsWritten() async throws {
        let viewModel = await openPanel()
        #expect(stored?.tabs == [TerminalTabRecord(customName: nil, folder: nil)])
        #expect(stored?.selectedIndex == 0)

        viewModel.newTab(workingDirectory: Self.server)
        #expect(stored?.tabs.map(\.folder) == [nil, Self.server])
        #expect(stored?.selectedIndex == 1)

        let first = try #require(viewModel.tabs.first)
        viewModel.beginRename(id: first.id)
        viewModel.commitRename(id: first.id, name: "logs")
        #expect(stored?.tabs.map(\.customName) == ["logs", nil])
        #expect(stored?.selectedIndex == 0) // Renaming selects the tab.

        viewModel.select(id: viewModel.tabs[1].id)
        #expect(stored?.selectedIndex == 1)

        viewModel.closeTab(id: first.id)
        #expect(stored?.tabs == [TerminalTabRecord(customName: nil, folder: Self.server)])
        #expect(stored?.selectedIndex == 0)

        viewModel.terminateAll()
        #expect(stored?.tabs.count == 1) // Closing the project keeps what it had.
    }

    @Test func reopeningRestoresOrderNamesSelectionAndFolders() async {
        remember([
            TerminalTabRecord(customName: "server", folder: Self.server),
            TerminalTabRecord(customName: nil, folder: nil),
            TerminalTabRecord(customName: "outside", folder: Self.outside),
        ], selected: 2)
        let viewModel = await openPanel()
        #expect(viewModel.tabs.map(\.customName) == ["server", nil, "outside"])
        #expect(viewModel.selectedTabID == viewModel.tabs[2].id)
        let folders = fixture.sessionProvider.configurations.map(\.workingDirectory)
        #expect(folders == [Self.server, fixture.projectRoot, Self.outside])
        // Fresh shells: each started once, none with a command typed.
        #expect(fixture.sessionProvider.sessions.map(\.startCount) == [1, 1, 1])
        #expect(fixture.sessionProvider.configurations.allSatisfy { $0.startupCommand == nil })
        #expect(stored?.tabs.map(\.customName) == ["server", nil, "outside"])
        viewModel.terminateAll()
    }

    @Test func missingFolderFallsBackToTheProjectRoot() async {
        remember([TerminalTabRecord(customName: "old", folder: Self.gone)], selected: 0)
        let viewModel = await openPanel()
        #expect(viewModel.tabs.map(\.customName) == ["old"])
        #expect(fixture.sessionProvider.configurations.map(\.workingDirectory) == [fixture.projectRoot])
        #expect(stored?.tabs == [TerminalTabRecord(customName: "old", folder: nil)])
        viewModel.terminateAll()
    }

    @Test func restoreIsCappedAndASelectionPastTheCapSelectsTheFirst() async {
        let names = (0 ..< Limits.maxRestoredTerminalTabs + 3).map { "tab \($0)" }
        remember(names.map { TerminalTabRecord(customName: $0, folder: nil) }, selected: names.count - 1)
        let viewModel = await openPanel()
        #expect(viewModel.tabs.compactMap(\.customName) == Array(names.prefix(Limits.maxRestoredTerminalTabs)))
        #expect(Limits.maxRestoredTerminalTabs == 12)
        #expect(viewModel.selectedTabID == viewModel.tabs.first?.id)
        viewModel.terminateAll()
    }

    @Test func toggleOffOpensOneTabAndForgetsTheProject() async {
        fixture.settings.set(false, for: AppSettings.restoresTerminalTabs)
        remember([
            TerminalTabRecord(customName: "server", folder: Self.server),
            TerminalTabRecord(customName: "logs", folder: nil),
        ], selected: 1)
        let viewModel = await openPanel()
        #expect(viewModel.tabs.count == 1)
        #expect(viewModel.tabs.first?.customName == nil)
        #expect(fixture.sessionProvider.configurations.map(\.workingDirectory) == [fixture.projectRoot])
        #expect(stored == nil)
        viewModel.newTab()
        #expect(stored == nil) // Nothing is remembered while the switch is off.
        viewModel.terminateAll()
    }

    @Test func aiSessionTabComesBackAsAPlainShellWithItsName() async throws {
        let first = await openPanel()
        #expect(first.openTab(workingDirectory: nil, startupCommand: "claude") != nil)
        let aiTab = try #require(first.tabs.last)
        first.beginRename(id: aiTab.id)
        first.commitRename(id: aiTab.id, name: "claude")
        first.terminateAll()
        #expect(fixture.sessionProvider.configurations.last?.startupCommand == "claude")

        let reopened = fixture.makeViewModel(memory: fixture.memory())
        await reopened.activate()
        #expect(reopened.tabs.map(\.customName) == [nil, "claude"])
        #expect(fixture.sessionProvider.configurations.suffix(2).allSatisfy { $0.startupCommand == nil })
        reopened.terminateAll()
    }

    @Test func folderReadUpdatesAndAFailedOrSlowReadKeepsTheLastFolder() async throws {
        await fixture.loader.load()
        let viewModel = fixture.makeViewModel(memory: fixture.memory(folderReadTimeout: .milliseconds(50)))
        await viewModel.activate()
        let session = try #require(fixture.session(of: viewModel.tabs.first))

        session.shellWorkingDirectoryResult = Self.server
        await viewModel.captureFolders()
        #expect(stored?.tabs.map(\.folder) == [Self.server])

        session.shellWorkingDirectoryResult = nil // The read fails.
        await viewModel.captureFolders()
        #expect(stored?.tabs.map(\.folder) == [Self.server])

        session.shellWorkingDirectoryResult = Self.outside
        session.shellWorkingDirectoryDelay = .seconds(5) // Slower than the timeout.
        let clock = ContinuousClock()
        let start = clock.now
        await viewModel.captureFolders()
        #expect(clock.now - start < .seconds(2))
        #expect(stored?.tabs.map(\.folder) == [Self.server])
        viewModel.terminateAll()
    }

    @Test func closingThePanelReadsTheFoldersBeforeTheShellsEnd() async throws {
        let viewModel = await openPanel()
        let session = try #require(fixture.session(of: viewModel.tabs.first))
        session.shellWorkingDirectoryResult = Self.outside
        #expect(await viewModel.confirmTermination(scope: .window))
        #expect(session.shellWorkingDirectoryReadCount >= 1)
        viewModel.terminateAll()
        #expect(stored?.tabs.map(\.folder) == [Self.outside])
        #expect(session.terminateCount == 1)
    }

    @Test func nothingIsReadOrWrittenWithoutAMemory() async {
        remember([TerminalTabRecord(customName: "server", folder: Self.server)], selected: 0)
        let before = fixture.settings.value(for: AppSettings.terminalOpenTabs)
        let viewModel = await fixture.makeActivatedViewModel()
        #expect(viewModel.tabs.count == 1)
        #expect(viewModel.tabs.first?.customName == nil)
        viewModel.newTab()
        viewModel.terminateAll()
        #expect(fixture.settings.value(for: AppSettings.terminalOpenTabs) == before)

        let fresh = TerminalTestFixture()
        let other = await fresh.makeActivatedViewModel()
        other.newTab()
        other.terminateAll()
        #expect(!fresh.settings.hasValue(for: AppSettings.terminalOpenTabs))
    }

    @Test func aPanelThatNeverOpenedTabsKeepsTheRecord() {
        remember([TerminalTabRecord(customName: "server", folder: Self.server)], selected: 0)
        let viewModel = fixture.makeViewModel(memory: fixture.memory())
        viewModel.terminateAll() // Closed before the environment was ready.
        #expect(stored?.tabs.map(\.customName) == ["server"])
    }

    @Test func aRecordOfAnotherVersionIsNotRestored() async {
        let record = TerminalTabsRecord(
            project: fixture.projectRoot,
            tabs: [TerminalTabRecord(customName: "future", folder: nil)],
            selectedIndex: 0,
            version: TerminalTabsRecord.currentVersion + 1
        )
        fixture.settings.set([record], for: AppSettings.terminalOpenTabs)
        let viewModel = await openPanel()
        #expect(viewModel.tabs.map(\.customName) == [nil])
        viewModel.terminateAll()
    }

    @Test func projectsAreRememberedApartAndCapped() {
        var records: [TerminalTabsRecord] = []
        for index in 0 ... Limits.maxRememberedTerminalTabProjects {
            let project = URL(filePath: "/projects/p\(index)", directoryHint: .isDirectory)
            let record = TerminalTabsRecord(
                project: project, tabs: [TerminalTabRecord(customName: nil, folder: nil)], selectedIndex: 0
            )
            records = TerminalTabsRecord.storing(record, in: records, limit: Limits.maxRememberedTerminalTabProjects)
        }
        #expect(records.count == Limits.maxRememberedTerminalTabProjects)
        #expect(records.first?.project.lastPathComponent == "p\(Limits.maxRememberedTerminalTabProjects)")
        #expect(!records.contains { $0.project.lastPathComponent == "p0" })
    }
}
