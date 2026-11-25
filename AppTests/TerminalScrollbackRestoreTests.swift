import CoreKit
import Foundation
@testable import Kite
import Testing

/// Restore terminal output (FR-TERM-25) over fake sessions, a fake store and in-memory settings: what close and quit
/// save, what a restored tab's session is given, and when saved files go (read, tab closed, cap, orphans; the setting
/// off deletes nothing).
@MainActor
struct TerminalScrollbackRestoreTests {
    private let fixture = TerminalTestFixture()
    private static let server = URL(filePath: "/projects/kite/server", directoryHint: .isDirectory)
    private static let output = "$ make test\nTiếng Việt 日本語\nok"

    private var stored: TerminalTabsRecord? {
        TerminalTabsRecord.record(
            for: fixture.projectRoot, in: fixture.settings.value(for: AppSettings.terminalOpenTabs)
        )
    }

    private func remember(_ tabs: [TerminalTabRecord], selected: Int? = 0, version: Int? = nil) {
        let record = TerminalTabsRecord(
            project: fixture.projectRoot, tabs: tabs, selectedIndex: selected,
            version: version ?? TerminalTabsRecord.currentVersion
        )
        fixture.settings.set([record], for: AppSettings.terminalOpenTabs)
    }

    private func openPanel(store: FakeTerminalScrollbackStore) async -> TerminalTabsViewModel {
        await fixture.loader.load()
        var memory = fixture.memory(existingFolders: [Self.server])
        memory.scrollback = store
        let viewModel = fixture.makeViewModel(memory: memory)
        await viewModel.activate()
        return viewModel
    }

    /// The panel closes as the app closes it: folders and output captured, then every shell ended.
    private func close(_ viewModel: TerminalTabsViewModel) async {
        await viewModel.captureFolders()
        viewModel.terminateAll()
    }

    @Test func settingKeyAndLimits() {
        #expect(AppSettings.terminalRestoresScrollback.name == "terminal.restoresScrollback")
        #expect(AppSettings.terminalRestoresScrollback.defaultValue)
        #expect(Limits.maxRestoredScrollbackLines == 2000)
        #expect(Limits.maxRestoredScrollbackBytes == 256 * 1024)
        #expect(TerminalTabsRecord.currentVersion == 4) // G4 added the AI session to resume.
    }

    @Test func closingSavesEachRunningTabsOutputAndRemembersTheFile() async throws {
        let store = FakeTerminalScrollbackStore()
        let viewModel = await openPanel(store: store)
        viewModel.newTab(workingDirectory: Self.server)
        let sessions = viewModel.tabs.compactMap { fixture.session(of: $0) }
        sessions[0].scrollbackTextResult = Self.output
        sessions[1].scrollbackTextResult = "second"
        await close(viewModel)
        let ids = try (stored?.tabs ?? []).map { try #require($0.scrollbackID) }
        #expect(ids.count == 2)
        #expect(await store.files == [ids[0]: Self.output, ids[1]: "second"])
        #expect(sessions[0].scrollbackTextRequests.map(\.maxLines) == [Limits.maxRestoredScrollbackLines])
        #expect(sessions[0].scrollbackTextRequests.map(\.maxBytes) == [Limits.maxRestoredScrollbackBytes])
    }

    @Test func aRestoredTabsSessionIsGivenTheTextAndTheFileIsDeleted() async throws {
        let id = UUID()
        let store = FakeTerminalScrollbackStore(files: [id: Self.output])
        remember([
            TerminalTabRecord(customName: "server", folder: Self.server, scrollbackID: id),
            TerminalTabRecord(customName: nil, folder: nil),
        ])
        let viewModel = await openPanel(store: store)
        #expect(fixture.sessionProvider.configurations.map(\.restoredScrollback) == [
            TerminalSavedScrollback(text: Self.output, savedAt: FakeTerminalScrollbackStore.firstSave), nil,
        ])
        #expect(await store.takenIDs == [id])
        #expect(await store.files.isEmpty)
        #expect(viewModel.tabs.allSatisfy { $0.scrollbackID == nil })
        #expect(stored?.tabs.compactMap(\.scrollbackID).isEmpty == true) // The record no longer points to it.
        let first = try #require(viewModel.tabs.first)
        viewModel.restart(id: first.id)
        #expect(fixture.sessionProvider.configurations.last?.restoredScrollback == nil) // Shown once.
        viewModel.terminateAll()
    }

    /// The separator shows when the output was saved (the close), not when the tab came back (FR-TERM-25).
    @Test func aRestoredTabKeepsTheTimeOfTheSaveNotOfTheRestore() async throws {
        let store = FakeTerminalScrollbackStore()
        let first = await openPanel(store: store)
        fixture.session(of: first.tabs.first)?.scrollbackTextResult = Self.output
        let closedAt = FakeTerminalScrollbackStore.firstSave.addingTimeInterval(3600)
        await store.setNow(closedAt)
        await close(first)
        await store.setNow(closedAt.addingTimeInterval(86400)) // Reopened a day later.
        let reopened = await openPanel(store: store)
        let configuration = try #require(fixture.sessionProvider.configurations.last)
        #expect(configuration.restoredScrollback == TerminalSavedScrollback(text: Self.output, savedAt: closedAt))
        reopened.terminateAll()
    }

    @Test func aVersion1RecordDecodesAndRestoresWithoutOutput() async throws {
        let json = """
        [{"version":1,"project":"file:///projects/kite/",\
        "tabs":[{"customName":"logs","folder":null}],"selectedIndex":0}]
        """
        let records = try JSONDecoder().decode([TerminalTabsRecord].self, from: Data(json.utf8))
        #expect(records.first?.tabs == [TerminalTabRecord(customName: "logs", folder: nil, scrollbackID: nil)])
        fixture.settings.set(records, for: AppSettings.terminalOpenTabs)
        let viewModel = await openPanel(store: FakeTerminalScrollbackStore())
        #expect(viewModel.tabs.map(\.customName) == ["logs"])
        #expect(fixture.sessionProvider.configurations.map(\.restoredScrollback) == [nil])
        #expect(stored?.version == TerminalTabsRecord.currentVersion)
        viewModel.terminateAll()
    }

    @Test func closingATabDeletesItsSavedOutput() async throws {
        let store = FakeTerminalScrollbackStore()
        let viewModel = await openPanel(store: store)
        viewModel.newTab()
        viewModel.tabs.compactMap { fixture.session(of: $0) }.forEach { $0.scrollbackTextResult = "text" }
        await viewModel.captureFolders() // A window close the user then cancelled: files saved, tabs still open.
        let closed = try #require(viewModel.tabs.first)
        let closedID = try #require(closed.scrollbackID)
        let keptID = try #require(viewModel.tabs.last?.scrollbackID)
        viewModel.closeTab(id: closed.id)
        #expect(await waitUntil { await store.files[closedID] == nil })
        #expect(await store.files[keptID] == "text")
        #expect(stored?.tabs.map(\.scrollbackID) == [keptID])
        viewModel.terminateAll()
    }

    @Test func outputOffSavesNothingAndDeletesNothing() async throws {
        let store = FakeTerminalScrollbackStore()
        let viewModel = await openPanel(store: store)
        let session = try #require(fixture.session(of: viewModel.tabs.first))
        session.scrollbackTextResult = "first"
        await viewModel.captureFolders()
        let id = try #require(viewModel.tabs.first?.scrollbackID)
        fixture.settings.set(false, for: AppSettings.terminalRestoresScrollback)
        session.scrollbackTextResult = "second"
        await close(viewModel)
        #expect(await store.saveCount == 1)
        #expect(await store.files == [id: "first"]) // Kept until read or until its tab closes (decision 7.2).
        #expect(stored?.tabs.map(\.scrollbackID) == [id])
        #expect(await store.removedIDs.isEmpty)
    }

    @Test func restoreTabsOffSavesNothing() async {
        let store = FakeTerminalScrollbackStore()
        let viewModel = await openPanel(store: store)
        fixture.session(of: viewModel.tabs.first)?.scrollbackTextResult = "text"
        fixture.settings.set(false, for: AppSettings.restoresTerminalTabs)
        await close(viewModel)
        #expect(await store.saveCount == 0)
        #expect(stored == nil)
    }

    @Test func emptyOutputSavesNoFile() async {
        let store = FakeTerminalScrollbackStore()
        let viewModel = await openPanel(store: store)
        await close(viewModel)
        #expect(await store.saveCount == 0)
        #expect(stored?.tabs.map(\.scrollbackID) == [nil])
    }

    @Test func aFailedSaveLeavesTheTabWithoutOutput() async {
        let store = FakeTerminalScrollbackStore()
        await store.failSaves(with: .cannotWrite(folder: URL(filePath: "/tmp/Scrollback")))
        let viewModel = await openPanel(store: store)
        fixture.session(of: viewModel.tabs.first)?.scrollbackTextResult = "text"
        await close(viewModel)
        #expect(await store.saveCount == 1)
        #expect(stored?.tabs.map(\.scrollbackID) == [nil])
    }

    @Test func aRecordDroppedByTheProjectCapDeletesItsFiles() async {
        let dropped = UUID()
        let oldest = TerminalTabsRecord(
            project: URL(filePath: "/projects/oldest", directoryHint: .isDirectory),
            tabs: [TerminalTabRecord(customName: nil, folder: nil, scrollbackID: dropped)], selectedIndex: 0
        )
        let others = (1 ..< Limits.maxRememberedTerminalTabProjects).map { index in
            TerminalTabsRecord(
                project: URL(filePath: "/projects/p\(index)", directoryHint: .isDirectory),
                tabs: [TerminalTabRecord(customName: nil, folder: nil)], selectedIndex: 0
            )
        }
        fixture.settings.set(others + [oldest], for: AppSettings.terminalOpenTabs)
        let store = FakeTerminalScrollbackStore(files: [dropped: "old"])
        let viewModel = await openPanel(store: store) // This project's record pushes the oldest out.
        #expect(await waitUntil { await store.files[dropped] == nil })
        #expect(await store.removedIDs.contains(dropped))
        viewModel.terminateAll()
    }

    @Test func filesNoRecordPointsToAreRemovedAtLaunch() async {
        let referenced = UUID()
        let other = TerminalTabsRecord(
            project: URL(filePath: "/projects/other", directoryHint: .isDirectory),
            tabs: [TerminalTabRecord(customName: nil, folder: nil, scrollbackID: referenced)], selectedIndex: 0
        )
        fixture.settings.set([other], for: AppSettings.terminalOpenTabs)
        let store = FakeTerminalScrollbackStore(files: [referenced: "kept", UUID(): "orphan"])
        let viewModel = await openPanel(store: store)
        #expect(await store.orphanSweeps.first == [referenced])
        #expect(await store.files == [referenced: "kept"])
        viewModel.terminateAll()
    }

    @Test func anAISessionTabsOutputComesBackInAPlainShell() async throws {
        let store = FakeTerminalScrollbackStore()
        let first = await openPanel(store: store)
        first.openTab(workingDirectory: nil, startupCommand: "claude")
        fixture.session(of: first.tabs.last)?.scrollbackTextResult = "claude output"
        await close(first)
        let reopened = await openPanel(store: store)
        let configuration = try #require(fixture.sessionProvider.configurations.last)
        #expect(configuration.restoredScrollback?.text == "claude output")
        #expect(configuration.startupCommand == nil)
        reopened.terminateAll()
    }
}
