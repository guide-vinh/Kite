import CoreKit
import Foundation
@testable import Kite
import Testing

/// Settings > General > AI Session: the field reads the typed setting, stores valid edits as typed, and keeps the last
/// valid value in effect for an invalid one.
@MainActor
struct GeneralSettingsAISessionTests {
    private let store = FakeSettingsStore()

    private var stored: String {
        store.value(for: AppSettings.aiSessionCommand)
    }

    @Test func theFieldStartsWithTheDefaultCommandFromOnePlace() {
        #expect(AppSettings.aiSessionCommand.defaultValue == AISessionCommand.defaultCommand)
        let viewModel = GeneralSettingsViewModel(store: store)
        #expect(viewModel.aiSessionCommand == AISessionCommand.defaultCommand)
        #expect(viewModel.aiSessionCommandError == nil)
    }

    @Test func aValidEditIsStoredAsTyped() {
        let viewModel = GeneralSettingsViewModel(store: store)
        viewModel.aiSessionCommand = "  kite-tool --flag "
        #expect(stored == "  kite-tool --flag ")
        #expect(viewModel.aiSessionCommandError == nil)
    }

    /// Empty is a valid value: it means the default command, and the field keeps showing what the user left.
    @Test func anEmptyFieldIsStoredEmpty() {
        let viewModel = GeneralSettingsViewModel(store: store)
        viewModel.aiSessionCommand = ""
        #expect(stored.isEmpty)
        #expect(viewModel.aiSessionCommand.isEmpty)
        #expect(viewModel.aiSessionCommandError == nil)
    }

    @Test func anInvalidValueShowsTheErrorAndKeepsTheLastValidOneInEffect() {
        let viewModel = GeneralSettingsViewModel(store: store)
        viewModel.aiSessionCommand = "valid-tool"
        viewModel.aiSessionCommand = "bad\ttool"
        #expect(stored == "valid-tool")
        #expect(viewModel.aiSessionCommandError == AISessionCommandError.containsControlCharacter.errorDescription)
    }

    @Test func fixingTheValueClearsTheError() {
        let viewModel = GeneralSettingsViewModel(store: store)
        viewModel.aiSessionCommand = "bad\ntool"
        viewModel.aiSessionCommand = "good-tool"
        #expect(viewModel.aiSessionCommandError == nil)
        #expect(stored == "good-tool")
    }

    /// `refresh()` (the tab appearing) drops an invalid edit: the field shows the value that is in effect.
    @Test func refreshGoesBackToTheStoredValue() {
        let viewModel = GeneralSettingsViewModel(store: store)
        viewModel.aiSessionCommand = "bad\ntool"
        viewModel.refresh()
        #expect(viewModel.aiSessionCommand == AISessionCommand.defaultCommand)
        #expect(viewModel.aiSessionCommandError == nil)
        #expect(stored == AISessionCommand.defaultCommand)
    }

    /// A value that became invalid outside the app is reported when the field is shown, and not rewritten.
    @Test func anInvalidStoredValueIsReported() {
        store.set("bad\ntool", for: AppSettings.aiSessionCommand)
        let viewModel = GeneralSettingsViewModel(store: store)
        #expect(viewModel.aiSessionCommandError != nil)
        #expect(stored == "bad\ntool")
    }
}
