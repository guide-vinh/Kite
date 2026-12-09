import CoreKit
import Foundation
@testable import Kite
import os
import TerminalKit
import Testing

/// Settings > Shell, Behaviour (FR-TERM-28/29/30, step 50 A8): the keys and their defaults (Shift-Return new line on,
/// copy on select off, ⌘V of images into AI agents on, new tabs in the project folder), the view model writing only
/// its key, a round trip through a real `UserDefaults` store (next launch), and the input behaviour the terminal reads
/// from the store.
@MainActor
struct TerminalBehaviorSettingsTests {
    private static let logger = Logger(subsystem: "kite.tests", category: "TerminalBehaviorSettingsTests")
    private let store = FakeSettingsStore()

    @Test func keysAndDefaults() {
        #expect(AppSettings.terminalShiftReturnSendsNewline.name == "terminal.shiftReturnSendsNewline")
        #expect(AppSettings.terminalShiftReturnSendsNewline.defaultValue == true)
        #expect(AppSettings.terminalCopiesOnSelect.name == "terminal.copiesOnSelect")
        #expect(AppSettings.terminalCopiesOnSelect.defaultValue == false)
        #expect(AppSettings.terminalPastesImagesIntoAgents.name == "terminal.pastesImagesIntoAgents")
        #expect(AppSettings.terminalPastesImagesIntoAgents.defaultValue == true)
        #expect(AppSettings.terminalOpensImagePathsOnClick.name == "terminal.opensImagePathsOnClick")
        #expect(AppSettings.terminalOpensImagePathsOnClick.defaultValue == true, "IMAGECLICK: on by default")
        #expect(AppSettings.terminalOpensFolderPathsOnClick.name == "terminal.opensFolderPathsOnClick")
        #expect(AppSettings.terminalOpensFolderPathsOnClick.defaultValue == true, "FOLDERLINK: on by default")
        #expect(AppSettings.terminalNewTabFolder.name == "terminal.newTabFolder")
        #expect(AppSettings.terminalNewTabFolder.defaultValue == .projectFolder)
        #expect(TerminalNewTabFolder.allCases.map(\.rawValue) == ["projectFolder", "currentTabFolder"])
    }

    @Test func viewModelStartsFromTheDefaults() {
        let viewModel = TerminalBehaviorSettingsViewModel(store: store)
        #expect(viewModel.shiftReturnSendsNewline == true)
        #expect(viewModel.copiesOnSelect == false)
        #expect(viewModel.pastesImagesIntoAgents == true)
        #expect(viewModel.opensImagePathsOnClick == true)
        #expect(viewModel.newTabFolder == .projectFolder)
        #expect(viewModel.newTabFolderChoices == [.projectFolder, .currentTabFolder])
        #expect(TerminalInputBehavior(store: store) == TerminalInputBehavior(
            shiftReturnSendsNewline: true, copiesOnSelect: false, pastesImagesIntoAgents: true,
            opensImagePathsOnClick: true, opensFolderPathsOnClick: true
        ))
    }

    @Test func eachControlWritesOnlyItsKey() {
        let viewModel = TerminalBehaviorSettingsViewModel(store: store)
        viewModel.copiesOnSelect = true
        #expect(store.value(for: AppSettings.terminalCopiesOnSelect) == true)
        #expect(!store.hasValue(for: AppSettings.terminalShiftReturnSendsNewline))
        #expect(!store.hasValue(for: AppSettings.terminalNewTabFolder))
        viewModel.shiftReturnSendsNewline = false
        #expect(store.value(for: AppSettings.terminalShiftReturnSendsNewline) == false)
        #expect(!store.hasValue(for: AppSettings.terminalNewTabFolder))
        viewModel.newTabFolder = .currentTabFolder
        #expect(store.value(for: AppSettings.terminalNewTabFolder) == .currentTabFolder)
        #expect(!store.hasValue(for: AppSettings.terminalPastesImagesIntoAgents))
        viewModel.pastesImagesIntoAgents = false
        #expect(store.value(for: AppSettings.terminalPastesImagesIntoAgents) == false)
        #expect(!store.hasValue(for: AppSettings.terminalOpensImagePathsOnClick))
        viewModel.opensImagePathsOnClick = false
        #expect(store.value(for: AppSettings.terminalOpensImagePathsOnClick) == false)
        #expect(TerminalInputBehavior(store: store).opensImagePathsOnClick == false)
        #expect(TerminalInputBehavior(store: store).opensFolderPathsOnClick, "its own switch")
        viewModel.opensFolderPathsOnClick = false
        #expect(TerminalInputBehavior(store: store).opensFolderPathsOnClick == false)
    }

    /// Open tabs read the store when a key or selection comes, so the behaviour changes as soon as the switch does.
    @Test func inputBehaviorFollowsTheSwitchesAtOnce() {
        let viewModel = TerminalBehaviorSettingsViewModel(store: store)
        let behavior = { TerminalInputBehavior(store: store) }
        viewModel.shiftReturnSendsNewline = false
        #expect(behavior().shiftReturnSendsNewline == false)
        viewModel.copiesOnSelect = true
        #expect(behavior().copiesOnSelect == true)
        viewModel.pastesImagesIntoAgents = false
        #expect(behavior().pastesImagesIntoAgents == false)
        viewModel.shiftReturnSendsNewline = true
        viewModel.copiesOnSelect = false
        viewModel.opensImagePathsOnClick = false
        #expect(behavior().opensImagePathsOnClick == false)
        viewModel.opensFolderPathsOnClick = false
        #expect(behavior().opensFolderPathsOnClick == false)
        #expect(behavior() == TerminalInputBehavior(shiftReturnSendsNewline: true, copiesOnSelect: false))
    }

    /// Every value written through a real `UserDefaults` store comes back in a new model (next launch).
    @Test func roundTripsThroughUserDefaults() throws {
        let suite = try TemporaryDefaultsSuite()
        defer { suite.remove() }
        let defaults = UserDefaultsSettingsStore(defaults: suite.defaults, logger: Self.logger)
        let viewModel = TerminalBehaviorSettingsViewModel(store: defaults)
        viewModel.shiftReturnSendsNewline = false
        viewModel.copiesOnSelect = true
        viewModel.newTabFolder = .currentTabFolder
        viewModel.pastesImagesIntoAgents = false
        viewModel.opensImagePathsOnClick = false
        viewModel.opensFolderPathsOnClick = false
        let reopened = TerminalBehaviorSettingsViewModel(store: defaults)
        #expect(reopened.shiftReturnSendsNewline == false)
        #expect(reopened.copiesOnSelect == true)
        #expect(reopened.pastesImagesIntoAgents == false)
        #expect(reopened.opensImagePathsOnClick == false)
        #expect(reopened.opensFolderPathsOnClick == false)
        #expect(reopened.newTabFolder == .currentTabFolder)
        #expect(TerminalInputBehavior(store: defaults) == TerminalInputBehavior(
            shiftReturnSendsNewline: false, copiesOnSelect: true, pastesImagesIntoAgents: false
        ))
    }

    @Test func unknownStoredFolderReadsAsTheProjectFolder() throws {
        let suite = try TemporaryDefaultsSuite()
        defer { suite.remove() }
        suite.defaults.set(Data("\"somewhere\"".utf8), forKey: AppSettings.terminalNewTabFolder.name)
        let defaults = UserDefaultsSettingsStore(defaults: suite.defaults, logger: Self.logger)
        #expect(TerminalBehaviorSettingsViewModel(store: defaults).newTabFolder == .projectFolder)
    }

    /// The Settings section's model writes to the store the providers and panels read.
    @Test func environmentSharesTheStore() {
        let environment = AppEnvironment(
            processEnvironment: [LaunchEnvironment.underTestKey: LaunchEnvironment.enabledValue]
        )
        #expect(environment.terminalBehaviorSettings.shiftReturnSendsNewline == true)
        environment.terminalBehaviorSettings.copiesOnSelect = true
        #expect(environment.settingsStore.value(for: AppSettings.terminalCopiesOnSelect) == true)
    }
}
