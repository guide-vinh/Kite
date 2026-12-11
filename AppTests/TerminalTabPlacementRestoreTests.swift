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
        onAdded: (@MainActor ([TerminalTab], EditorAreaTerminalEntry) -> Void)? = nil
    ) async -> TerminalTabsViewModel {
        await fixture.loader.load()
        let viewModel = fixture.makeViewModel(memory: fixture.memory())
        viewModel.onEditorAreaTabsAdded = onAdded
        await viewModel.activate()
        return viewModel
    }

    @Test func placementIsWrittenAndComesBackInOrder() async {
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

        var added: [(names: [String?], entry: EditorAreaTerminalEntry)] = []
        let second = await openPanel { tabs, entry in added.append((tabs.map(\.customName), entry)) }
        #expect(second.tabs.map(\.isInEditorArea) == [true, false, true])
        #expect(second.editorAreaTabs.map(\.customName) == ["upper one", "upper two"])
        #expect(second.selectedTabID == second.tabs[1].id)
        #expect(added.map(\.names) == [["upper one", "upper two"]])
        #expect(added.map(\.entry) == [.restored(active: nil)], "no editor-area terminal was active")
        // swiftformat:disable:next preferKeyPath - a key path in `#expect` does not compile (the macro sees `rethrows`).
        #expect(second.tabs.allSatisfy { $0.isRunning })
    }

    @Test func aSelectedIndexOnAnEditorAreaTabSelectsThePanelsFirstTab() async {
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

    @Test func onlyEditorAreaTabsRestoreToAnEmptyPanel() async {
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

    @Test func theEditorAreasActiveTerminalIsWrittenAndRestoredAsActive() async {
        let first = await openPanel()
        first.newTab()
        let ids = first.tabs.map(\.id)
        first.moveToEditorArea(id: ids[0])
        first.moveToEditorArea(id: ids[1])
        first.newTab() // The panel keeps a tab.
        first.editorAreaActivated(ids[1])
        #expect(stored?.tabs.map(\.isEditorAreaActive) == [nil, true, nil])
        first.editorAreaActivated(nil) // A file tab became active.
        #expect(stored?.tabs.map(\.isEditorAreaActive) == [nil, nil, nil])
        first.editorAreaActivated(ids[1])
        first.terminateAll()

        var entries: [EditorAreaTerminalEntry] = []
        var addedIDs: [[UUID]] = []
        let second = await openPanel { tabs, entry in
            entries.append(entry)
            addedIDs.append(tabs.map(\.id))
        }
        let upper = second.editorAreaTabs
        #expect(upper.count == 2)
        #expect(addedIDs == [upper.map(\.id)])
        #expect(entries == [.restored(active: upper[1].id)], "the second editor-area terminal was active")
    }

    /// PANERESTORE (run 48717331244 h11): in Tabs layout a record written with every terminal already in the editor
    /// area and none active means a file or diff tab had the keyboard; the panel's selection must not become the
    /// shown terminal, or it takes the keyboard (and its pane) from that file. A panel-era record still shows it.
    @Test(arguments: [true, false])
    func inTabsLayoutOnlyAPanelEraSelectionIsShown(writtenInEditorArea: Bool) async {
        fixture.settings.set([fixture.projectRoot], for: AppSettings.terminalTabsLayoutProjects)
        let record = TerminalTabsRecord(
            project: fixture.projectRoot,
            tabs: [
                TerminalTabRecord(
                    customName: "left", folder: nil, isInEditorArea: writtenInEditorArea, editorStripIndex: 0
                ),
                TerminalTabRecord(
                    customName: "right", folder: nil, isInEditorArea: writtenInEditorArea, editorStripIndex: 2,
                    isInSecondaryPane: true
                ),
            ],
            selectedIndex: 0
        )
        fixture.settings.set([record], for: AppSettings.terminalOpenTabs)
        var entries: [EditorAreaTerminalEntry] = []
        let viewModel = await openPanel { _, entry in entries.append(entry) }
        #expect(viewModel.editorAreaTabs.count == 2)
        guard case let .restored(active, _, _, _) = entries.first else {
            Issue.record("the terminals were not restored into the editor area: \(entries)")
            return
        }
        if writtenInEditorArea {
            #expect(active == nil, "a file had the keyboard at quit: no terminal is shown over it")
        } else {
            #expect(active == viewModel.editorAreaTabs.first?.id, "the panel-era selection becomes the shown tab")
        }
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
        let active = TerminalTabRecord(customName: nil, folder: nil, isInEditorArea: true, isEditorAreaActive: true)
        #expect(try JSONDecoder().decode(TerminalTabRecord.self, from: JSONEncoder().encode(active)) == active)
        #expect(TerminalTabRecord(customName: nil, folder: nil, isEditorAreaActive: true).isEditorAreaActive == nil)
        #expect(!panelJSON.contains("isEditorAreaActive"))
        #expect(TerminalTabsRecord.currentVersion == 4, "no version bump: older builds still restore the tabs")
    }
}
