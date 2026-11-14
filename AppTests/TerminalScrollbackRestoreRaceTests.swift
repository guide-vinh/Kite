import CoreKit
import Foundation
@testable import Kite
import Testing

/// Brief 49 fix round 2, N10: the saved output of remembered tabs is read (and its files deleted) only once the restore
/// goes ahead. A tab the user opens while the folders are checked wins as before, and then no saved output is taken.
@MainActor
struct TerminalScrollbackRestoreRaceTests {
    /// Opens a tab in the panel from inside the folder check, as a user click would land during it.
    @MainActor
    private final class UserClick {
        weak var panel: TerminalTabsViewModel?
        private(set) var clicks = 0

        func openTab() {
            guard clicks == 0 else {
                return
            }
            clicks += 1
            panel?.openTab(workingDirectory: nil)
        }
    }

    private let fixture = TerminalTestFixture()
    private static let server = URL(filePath: "/projects/kite/server", directoryHint: .isDirectory)

    private func remember(_ id: UUID) {
        let record = TerminalTabsRecord(
            project: fixture.projectRoot,
            tabs: [TerminalTabRecord(customName: "server", folder: Self.server, scrollbackID: id)],
            selectedIndex: 0
        )
        fixture.settings.set([record], for: AppSettings.terminalOpenTabs)
    }

    private func panel(store: FakeTerminalScrollbackStore, click: UserClick?) async -> TerminalTabsViewModel {
        await fixture.loader.load()
        var memory = TerminalTabsMemory(store: fixture.settings, folderExists: { _ in
            await click?.openTab()
            return true
        })
        memory.scrollback = store
        let viewModel = fixture.makeViewModel(memory: memory)
        click?.panel = viewModel
        await viewModel.activate()
        return viewModel
    }

    @Test func aTabOpenedDuringTheFolderCheckTakesNoSavedOutput() async {
        let id = UUID()
        let store = FakeTerminalScrollbackStore(files: [id: "saved output"])
        remember(id)
        let click = UserClick()
        let viewModel = await panel(store: store, click: click)
        defer { viewModel.terminateAll() }
        #expect(click.clicks == 1)
        #expect(viewModel.tabs.map(\.customName) == [nil], "the user's tab wins; nothing is restored")
        #expect(await store.takenIDs.isEmpty, "the restore did not go ahead: no file was read")
        #expect(fixture.sessionProvider.configurations.allSatisfy { $0.restoredScrollback == nil })
    }

    @Test func aRestoreThatGoesAheadStillTakesTheOutput() async {
        let id = UUID()
        let store = FakeTerminalScrollbackStore(files: [id: "saved output"])
        remember(id)
        let viewModel = await panel(store: store, click: nil)
        defer { viewModel.terminateAll() }
        #expect(viewModel.tabs.map(\.customName) == ["server"])
        #expect(await store.takenIDs == [id])
        #expect(fixture.sessionProvider.configurations.map(\.restoredScrollback?.text) == ["saved output"])
    }
}
