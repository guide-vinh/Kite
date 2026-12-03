import CoreKit
import Foundation
@testable import Kite
import Testing

/// DRAGTABS in the terminal panel: a pill dropped in the panel's strip reorders only the panel (the editor area's
/// terminals keep their places), a terminal dropped back into the panel lands at the slot, the editor strip's order is
/// taken over, and every order is written for the restore and comes back; sessions are never restarted.
@MainActor
struct TerminalTabReorderTests {
    private let fixture = TerminalTestFixture()

    private var stored: TerminalTabsRecord? {
        TerminalTabsRecord.record(
            for: fixture.projectRoot, in: fixture.settings.value(for: AppSettings.terminalOpenTabs)
        )
    }

    private func openPanel(
        tabs count: Int, onAdded: (@MainActor ([TerminalTab], EditorAreaTerminalEntry) -> Void)? = nil
    ) async -> TerminalTabsViewModel {
        await fixture.loader.load()
        let viewModel = fixture.makeViewModel(memory: fixture.memory())
        viewModel.onEditorAreaTabsAdded = onAdded
        await viewModel.activate()
        while viewModel.tabs.count < count {
            viewModel.newTab()
        }
        return viewModel
    }

    private func name(_ viewModel: TerminalTabsViewModel, _ names: [String]) {
        for (tab, name) in zip(viewModel.tabs, names) {
            viewModel.beginRename(id: tab.id)
            viewModel.commitRename(id: tab.id, name: name)
        }
    }

    @Test func aPanelDropReordersOnlyThePanel() async throws {
        let viewModel = await openPanel(tabs: 4)
        name(viewModel, ["a", "B", "c", "d"])
        let ids = viewModel.tabs.map(\.id)
        viewModel.moveToEditorArea(id: ids[1])

        viewModel.movePanelTab(id: ids[3], toSlot: 0) // d before a.
        #expect(viewModel.panelTabs.map(\.customName) == ["d", "a", "c"])
        #expect(viewModel.tabs.map(\.customName) == ["d", "B", "a", "c"], "B keeps its place")
        viewModel.movePanelTab(id: ids[3], toSlot: 1) // Its own place: nothing.
        #expect(viewModel.panelTabs.map(\.customName) == ["d", "a", "c"])
        viewModel.movePanelTab(id: ids[3], toSlot: 3) // To the end.
        #expect(viewModel.panelTabs.map(\.customName) == ["a", "c", "d"])
        #expect(stored?.tabs.map(\.customName) == ["a", "B", "c", "d"])
        #expect(fixture.sessionProvider.sessions.allSatisfy { $0.startCount == 1 && $0.terminateCount == 0 })
    }

    @Test func aTerminalDroppedBackLandsAtTheSlotSelected() async throws {
        let viewModel = await openPanel(tabs: 3)
        name(viewModel, ["a", "b", "c"])
        let ids = viewModel.tabs.map(\.id)
        let tab = viewModel.tabs[2]
        let session = try #require(tab.session)
        viewModel.moveToEditorArea(id: ids[2])

        #expect(viewModel.moveToPanel(id: ids[2], atSlot: 1) === tab)
        #expect(viewModel.panelTabs.map(\.customName) == ["a", "c", "b"])
        #expect(viewModel.selectedTabID == ids[2])
        #expect(tab.session === session)
        viewModel.moveToEditorArea(id: ids[2])
        viewModel.moveToPanel(id: ids[2], atSlot: 99) // Beyond: the end.
        #expect(viewModel.panelTabs.map(\.customName) == ["a", "b", "c"])
        #expect(fixture.sessionProvider.sessions.allSatisfy { $0.startCount == 1 && $0.terminateCount == 0 })
    }

    @Test func theEditorStripsOrderIsTakenAndRestored() async throws {
        let first = await openPanel(tabs: 4)
        name(first, ["U1", "p", "U2", "U3"])
        let ids = first.tabs.map(\.id)
        first.moveToEditorArea(id: ids[0])
        first.moveToEditorArea(id: ids[2])
        first.moveToEditorArea(id: ids[3])
        first.editorStripIndex = { id in [ids[3]: 0, ids[0]: 2, ids[2]: 3][id] }

        first.setEditorAreaOrder([ids[3], ids[0], ids[2]])
        #expect(first.editorAreaTabs.map(\.customName) == ["U3", "U1", "U2"])
        #expect(first.tabs.map(\.customName) == ["U3", "p", "U1", "U2"], "the panel tab keeps its place")
        #expect(stored?.tabs.map(\.editorStripIndex) == [0, nil, 2, 3])
        first.terminateAll()

        var added: [EditorAreaTerminalEntry] = []
        let second = await openPanel(tabs: 0) { _, entry in added.append(entry) }
        #expect(second.editorAreaTabs.map(\.customName) == ["U3", "U1", "U2"])
        let upper = second.editorAreaTabs.map(\.id)
        #expect(added == [.restored(active: nil, stripIndexes: [upper[0]: 0, upper[1]: 2, upper[2]: 3])])
    }

    @Test func theStripIndexIsWrittenOnlyForTheEditorArea() throws {
        let panel = TerminalTabRecord(customName: nil, folder: nil, editorStripIndex: 3)
        #expect(panel.editorStripIndex == nil)
        let json = try String(decoding: JSONEncoder().encode(panel), as: UTF8.self)
        #expect(!json.contains("editorStripIndex"))
        let upper = TerminalTabRecord(customName: nil, folder: nil, isInEditorArea: true, editorStripIndex: 3)
        #expect(try JSONDecoder().decode(TerminalTabRecord.self, from: JSONEncoder().encode(upper)) == upper)
        let older = Data(#"{"customName":"old","isInEditorArea":true}"#.utf8) // TERMTAB 0.1.8, before DRAGTABS.
        #expect(try JSONDecoder().decode(TerminalTabRecord.self, from: older).editorStripIndex == nil)
    }
}
