import CoreKit
import Foundation
@testable import Kite
import Testing

/// TERMTAB's restore: each tab's place (panel or editor area) is written with the tab and comes back in order on the
/// next launch; the panel's selection is never an editor-area tab; a record without the key (an older build) restores
/// to the panel, and the key decodes in a record an older build wrote alongside.
@MainActor
struct TerminalTabPlacementRestoreTests {
    private let fixture = TerminalTestFixture()

    private var stored: TerminalTabsRecord? {
        TerminalTabsRecord.record(
            for: fixture.projectRoot, in: fixture.settings.value(for: AppSettings.terminalOpenTabs)
        )
    }

    private func openPanel(
        onAdded: (@MainActor ([TerminalTab], Bool) -> Void)? = nil
    ) async -> TerminalTabsViewModel {
        await fixture.loader.load()
        let viewModel = fixture.makeViewModel(memory: fixture.memory())
        viewModel.onEditorAreaTabsAdded = onAdded
        await viewModel.activate()
        return viewModel
    }

    @Test func placementIsWrittenAndComesBackInOrder() async throws {
        let first = await openPanel()
        first.newTab()
        first.newTab()
        let ids = first.tabs.map(\.id)
        first.beginRename(id: ids[0])
        first.commitRename(id: ids[0], name: "upper one")
        first.beginRename(id: ids[2])
        first.commitRename(id: ids[2], name: "upper two")
        first.moveToEditorArea(id: ids[0])
        first.moveToEditorArea(id: ids[2])
        first.select(id: ids[1])
        #expect(stored?.tabs.map(\.isInEditorArea) == [true, nil, true])
        #expect(stored?.selectedIndex == 1)
        first.terminateAll()

        var added: [(names: [String?], activate: Bool)] = []
        let second = await openPanel { tabs, activate in added.append((tabs.map(\.customName), activate)) }
        #expect(second.tabs.map(\.isInEditorArea) == [true, false, true])
        #expect(second.editorAreaTabs.map(\.customName) == ["upper one", "upper two"])
        #expect(second.selectedTabID == second.tabs[1].id)
        #expect(added.map(\.names) == [["upper one", "upper two"]])
        #expect(added.map(\.activate) == [false], "restored tabs do not take the editor area")
        #expect(second.tabs.allSatisfy { $0.isRunning })
    }

    @Test func aSelectedIndexOnAnEditorAreaTabSelectsThePanelsFirstTab() async throws {
        let record = TerminalTabsRecord(
            project: fixture.projectRoot,
            tabs: [
                TerminalTabRecord(customName: "upper", folder: nil, isInEditorArea: true),
                TerminalTabRecord(customName: "lower", folder: nil),
            ],
            selectedIndex: 0
        )
        fixture.settings.set([record], for: AppSettings.terminalOpenTabs)
        let viewModel = await openPanel()
        #expect(viewModel.selectedTab?.customName == "lower")
    }

    @Test func onlyEditorAreaTabsRestoreToAnEmptyPanel() async throws {
        let record = TerminalTabsRecord(
            project: fixture.projectRoot,
            tabs: [TerminalTabRecord(customName: "upper", folder: nil, isInEditorArea: true)],
            selectedIndex: 0
        )
        fixture.settings.set([record], for: AppSettings.terminalOpenTabs)
        let viewModel = await openPanel()
        #expect(viewModel.panelTabs.isEmpty)
        #expect(viewModel.selectedTabID == nil)
        #expect(viewModel.editorAreaTabs.count == 1)
    }

    @Test func theKeyIsOptionalAndNeverWrittenForThePanel() throws {
        let panel = TerminalTabRecord(customName: nil, folder: nil)
        let panelJSON = try String(decoding: JSONEncoder().encode(panel), as: UTF8.self)
        #expect(!panelJSON.contains("isInEditorArea"))
        let older = Data(#"{"customName":"old"}"#.utf8) // A record written before 0.1.8.
        let decoded = try JSONDecoder().decode(TerminalTabRecord.self, from: older)
        #expect(decoded.isInEditorArea == nil)
        let upper = TerminalTabRecord(customName: nil, folder: nil, isInEditorArea: true)
        let roundTrip = try JSONDecoder().decode(TerminalTabRecord.self, from: JSONEncoder().encode(upper))
        #expect(roundTrip == upper)
        #expect(roundTrip.isInEditorArea == true)
        #expect(TerminalTabsRecord.currentVersion == 4, "no version bump: older builds still restore the tabs")
    }
}
