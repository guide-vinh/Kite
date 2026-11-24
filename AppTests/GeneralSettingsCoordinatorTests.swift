import Foundation
@testable import Kite
import Testing

/// Step 52, Settings > General > AI agents: the coordinator folder row (Choose…, Clear, re-read on refresh) and the
/// session naming switch.
@MainActor
struct GeneralSettingsCoordinatorTests {
    private let store = FakeSettingsStore()
    private let picker = FakeFolderPicker()

    private func makeViewModel() -> GeneralSettingsViewModel {
        GeneralSettingsViewModel(store: store, coordinatorFolderPicker: picker)
    }

    @Test func noFolderIsShownAsNotSet() {
        let viewModel = makeViewModel()
        #expect(viewModel.coordinatorFolderPath.isEmpty)
        #expect(viewModel.coordinatorFolderDisplayPath == nil)
    }

    @Test func chooseStoresThePickedFolder() async {
        picker.result = URL(filePath: "/work/Hub", directoryHint: .isDirectory)
        let viewModel = makeViewModel()
        await viewModel.chooseCoordinatorFolder()
        #expect(store.value(for: AppSettings.aiCoordinatorFolder) == "/work/Hub/")
        #expect(viewModel.coordinatorFolderDisplayPath == "/work/Hub")
    }

    @Test func cancellingChooseKeepsTheFolder() async {
        store.set("/work/Hub", for: AppSettings.aiCoordinatorFolder)
        let viewModel = makeViewModel()
        await viewModel.chooseCoordinatorFolder()
        #expect(picker.pickCount == 1)
        #expect(store.value(for: AppSettings.aiCoordinatorFolder) == "/work/Hub")
    }

    /// Choose… turns down a project folder (its own CLAUDE.md, no hub marker): cancel keeps the stored folder.
    @Test func chooseNeverStoresAProject() async {
        let project = URL(filePath: "/work/Messenger", directoryHint: .isDirectory)
        store.set("/work/Hub", for: AppSettings.aiCoordinatorFolder)
        picker.result = project
        let rejecter = FakeCoordinatorFolderRejecter()
        let chooser = CoordinatorFolderChooser(
            picker: picker, inspector: FakeCoordinatorHubFolderInspector(states: [project: .projectNotHub]),
            rejecter: rejecter
        )
        let viewModel = GeneralSettingsViewModel(store: store, coordinatorFolderPicker: chooser)
        await viewModel.chooseCoordinatorFolder()
        #expect(rejecter.rejected == [project])
        #expect(store.value(for: AppSettings.aiCoordinatorFolder) == "/work/Hub")
        #expect(viewModel.coordinatorFolderPath == "/work/Hub")
    }

    /// Choose Another Folder… after a project: the next pick is stored.
    @Test func chooseAnotherFolderAfterAProjectStoresTheNextPick() async {
        let project = URL(filePath: "/work/Messenger", directoryHint: .isDirectory)
        picker.queued = [project, URL(filePath: "/work/Hub", directoryHint: .isDirectory)]
        let rejecter = FakeCoordinatorFolderRejecter()
        rejecter.choosesAnother = true
        let chooser = CoordinatorFolderChooser(
            picker: picker, inspector: FakeCoordinatorHubFolderInspector(states: [project: .projectNotHub]),
            rejecter: rejecter
        )
        let viewModel = GeneralSettingsViewModel(store: store, coordinatorFolderPicker: chooser)
        await viewModel.chooseCoordinatorFolder()
        #expect(picker.pickCount == 2)
        #expect(store.value(for: AppSettings.aiCoordinatorFolder) == "/work/Hub/")
    }

    @Test func clearForgetsTheFolder() {
        store.set("/work/Hub", for: AppSettings.aiCoordinatorFolder)
        let viewModel = makeViewModel()
        viewModel.clearCoordinatorFolder()
        #expect(store.value(for: AppSettings.aiCoordinatorFolder).isEmpty)
        #expect(viewModel.coordinatorFolderDisplayPath == nil)
    }

    @Test func theHomeFolderIsShownAsTilde() {
        let home = FileManager.default.homeDirectoryForCurrentUser.appending(path: "Hub")
        store.set(home.path(percentEncoded: false), for: AppSettings.aiCoordinatorFolder)
        #expect(makeViewModel().coordinatorFolderDisplayPath == "~/Hub")
    }

    /// The first Window → Coordinator stores the folder while Settings is open: the row follows on refresh.
    @Test func refreshReadsAFolderStoredElsewhere() {
        let viewModel = makeViewModel()
        store.set("/work/Hub", for: AppSettings.aiCoordinatorFolder)
        viewModel.refresh()
        #expect(viewModel.coordinatorFolderPath == "/work/Hub")
    }

    @Test func theNamingSwitchIsStored() {
        let viewModel = makeViewModel()
        #expect(viewModel.namesClaudeSessions)
        viewModel.namesClaudeSessions = false
        #expect(store.value(for: AppSettings.aiNamesClaudeSessions) == false)
        #expect(!GeneralSettingsViewModel(store: store, coordinatorFolderPicker: picker).namesClaudeSessions)
    }

    @Test func theNewStringsReadInBothLanguages() throws {
        let english = try LocalizationBundle.bundle(for: "en")
        let vietnamese = try LocalizationBundle.bundle(for: "vi")
        let keys = [
            "settings.general.aiAgents.namesSessions", "settings.general.aiAgents.namesSessions.note",
            "settings.general.aiAgents.coordinatorFolder", "settings.general.aiAgents.coordinatorFolder.none",
            "settings.general.aiAgents.coordinatorFolder.clear", "settings.general.aiAgents.coordinatorFolder.choose",
            "settings.general.aiAgents.coordinatorFolder.clear.help",
            "settings.general.aiAgents.coordinatorFolder.choose.help",
        ]
        for key in keys {
            let en = english.localizedString(forKey: key, value: nil, table: "Settings")
            let vi = vietnamese.localizedString(forKey: key, value: nil, table: "Settings")
            #expect(en != key && vi != key && en != vi, "\(key)")
        }
        #expect(vietnamese.localizedString(forKey: "settings.general.aiAgents", value: nil, table: "Settings")
            == "Agent AI")
    }
}
