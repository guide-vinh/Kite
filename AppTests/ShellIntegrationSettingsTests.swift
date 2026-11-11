import CoreKit
import Foundation
@testable import Kite
import os
import Testing

/// Shell integration in the App (FR-TERM-19, brief 49 Peer 1): the typed setting and its Settings → General row
/// (EN / VI), the install in the environment-ready step (failure: no integration, terminals still start), the folder
/// under Application Support, and new tabs getting the setup only while the setting is on.
@MainActor
struct ShellIntegrationSettingsTests {
    private static let folder = FileManager.default.temporaryDirectory
        .appending(path: "ShellIntegrationSettingsTests/zsh", directoryHint: .isDirectory)
    private static let logger = Logger(subsystem: "kite.tests", category: "ShellIntegration")
    private let store = FakeSettingsStore()

    @Test func theSwitchIsOnByDefaultAndWritesItsKey() {
        #expect(AppSettings.terminalShellIntegration.name == "terminal.shellIntegration")
        #expect(GeneralSettingsViewModel(store: store).shellIntegration)
        #expect(!store.hasValue(for: AppSettings.terminalShellIntegration))
        GeneralSettingsViewModel(store: store).shellIntegration = false
        #expect(!store.value(for: AppSettings.terminalShellIntegration))
        #expect(!GeneralSettingsViewModel(store: store).shellIntegration)
    }

    @Test(arguments: [
        ("en", "Shell integration (zsh)", "Lets Kite remember commands and mark prompts. New tabs only.", "Terminal"),
        ("vi", "Tích hợp shell (zsh)", "Chỉ áp dụng cho tab mới", "Terminal"),
    ])
    func theRowsTextInBothLanguages(language: String, title: String, note: String, group: String) throws {
        let bundle = try LocalizationBundle.bundle(for: language)
        let text = { (key: String) in bundle.localizedString(forKey: key, value: nil, table: "Settings") }
        #expect(text("settings.general.shellIntegration") == title)
        #expect(text("settings.general.shellIntegration.note").contains(note))
        #expect(text("settings.general.terminal") == group)
    }

    @Test func theWrapperFolderIsUnderApplicationSupportByBundleIdentifier() throws {
        let support = FileManager.default.temporaryDirectory.appending(path: "Support", directoryHint: .isDirectory)
        let folder = try #require(
            ShellIntegrationPreparer.wrapperFolder(bundleIdentifier: "app.id", applicationSupport: support)
        )
        #expect(folder == support.appending(path: "app.id/ShellIntegration/zsh", directoryHint: .isDirectory))
        #expect(ShellIntegrationPreparer.wrapperFolder(bundleIdentifier: nil, applicationSupport: support) == nil)
        #expect(ShellIntegrationPreparer.wrapperFolder(bundleIdentifier: "", applicationSupport: support) == nil)
        #expect(ShellIntegrationPreparer.wrapperFolder(bundleIdentifier: "app.id", applicationSupport: nil) == nil)
    }

    @Test func theLoaderInstallsOnceWithTheEnvironment() async {
        let installer = FakeShellIntegrationInstaller()
        let preparer = ShellIntegrationPreparer(installer: installer, folder: Self.folder, logger: Self.logger)
        let loader = ShellEnvironmentLoader(
            provider: FakeShellEnvironmentProvider(), shellIntegrationPreparer: preparer
        )
        #expect(loader.shellIntegration == nil)
        await loader.load()
        await loader.load()
        #expect(loader.state == .ready(FakeShellEnvironmentProvider.sample))
        #expect(loader.shellIntegration == ShellIntegrationSetup(wrapperFolder: Self.folder))
        #expect(await installer.folders == [Self.folder])
    }

    @Test func aFailedInstallLeavesTheIntegrationOffAndTheEnvironmentReady() async {
        let installer = FakeShellIntegrationInstaller(error: .cannotWrite(folder: Self.folder))
        let preparer = ShellIntegrationPreparer(installer: installer, folder: Self.folder, logger: Self.logger)
        let loader = ShellEnvironmentLoader(
            provider: FakeShellEnvironmentProvider(), shellIntegrationPreparer: preparer
        )
        await loader.load()
        #expect(loader.state == .ready(FakeShellEnvironmentProvider.sample))
        #expect(loader.shellIntegration == nil)
    }

    @Test func noPreparerUnderTests() {
        #expect(AppEnvironment.shellIntegrationPreparer(bundle: .main, isUnderTest: true, logger: Self.logger) == nil)
    }

    @Test func newTabsGetTheSetupOnlyWhileTheSettingIsOn() {
        let appearance = AppearanceSettingsViewModel(store: store, appearanceApplier: FakeAppearanceApplier())
        let setup = ShellIntegrationSetup(wrapperFolder: Self.folder)
        let store = store
        let factory = TerminalConfigurationFactory(
            appearance: appearance, projectRoot: Self.folder,
            shellIntegration: { store.value(for: AppSettings.terminalShellIntegration) ? .success(setup) : nil }
        )
        let environment = ShellEnvironment(shell: nil, variables: [:], source: .loginShell)
        #expect(factory.configuration(for: environment).shellIntegration == setup)
        store.set(false, for: AppSettings.terminalShellIntegration)
        #expect(factory.configuration(for: environment).shellIntegration == nil)
        let plain = TerminalConfigurationFactory(appearance: appearance, projectRoot: Self.folder)
        #expect(plain.configuration(for: environment).shellIntegration == nil)
    }
}
