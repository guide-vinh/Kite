import CoreKit
import Foundation
@testable import Kite
import os
import Testing

/// Brief 49 fix round 2, S2: a failed shell integration install is kept and shown, not just logged. The loader keeps
/// the error; new tabs carry it (`TerminalConfiguration.shellIntegrationFailure`, status `.unavailable`, never `.off`);
/// Command History's note and Settings → General's Shell integration hint show the readable message (EN and VI).
@MainActor
struct ShellIntegrationInstallErrorTests {
    private static let folder = FileManager.default.temporaryDirectory
        .appending(path: "ShellIntegrationInstallErrorTests/zsh", directoryHint: .isDirectory)
    private static let logger = Logger(subsystem: "kite.tests", category: "ShellIntegration")
    private static let error = ShellIntegrationError.cannotWrite(folder: folder)
    private let store = FakeSettingsStore()

    private static func failedLoader() async -> ShellEnvironmentLoader {
        let installer = FakeShellIntegrationInstaller(error: error)
        let preparer = ShellIntegrationPreparer(installer: installer, folder: folder, logger: logger)
        let loader = ShellEnvironmentLoader(
            provider: FakeShellEnvironmentProvider(),
            shellIntegrationPreparer: preparer
        )
        await loader.load()
        return loader
    }

    @Test func theLoaderKeepsTheInstallError() async {
        let loader = await Self.failedLoader()
        #expect(loader.shellIntegration == nil)
        #expect(loader.shellIntegrationError == Self.error)
        #expect(loader.shellIntegrationResult == .failure(Self.error))
        let installed = ShellEnvironmentLoader(
            provider: FakeShellEnvironmentProvider(),
            shellIntegrationPreparer: ShellIntegrationPreparer(
                installer: FakeShellIntegrationInstaller(), folder: Self.folder, logger: Self.logger
            )
        )
        await installed.load()
        #expect(installed.shellIntegrationError == nil)
        #expect(installed.shellIntegrationResult == .success(ShellIntegrationSetup(wrapperFolder: Self.folder)))
    }

    @Test func aNewTabCarriesTheFailureOnlyWhileTheSettingIsOn() async {
        let loader = await Self.failedLoader()
        let appearance = AppearanceSettingsViewModel(store: store, appearanceApplier: FakeAppearanceApplier())
        let store = store
        let factory = TerminalConfigurationFactory(appearance: appearance, projectRoot: Self.folder) {
            store.value(for: AppSettings.terminalShellIntegration) ? loader.shellIntegrationResult : nil
        }
        let environment = ShellEnvironment(shell: nil, variables: [:], source: .loginShell)
        let on = factory.configuration(for: environment)
        #expect(on.shellIntegration == nil && on.shellIntegrationFailure == Self.error)
        store.set(false, for: AppSettings.terminalShellIntegration)
        let off = factory.configuration(for: environment)
        #expect(off.shellIntegration == nil && off.shellIntegrationFailure == nil)
    }

    @Test func theNoteShowsTheErrorAfterRecordingAndTheSwitch() {
        let unavailable = CommandHistoryNotice.integrationUnavailable(Self.error)
        #expect(CommandHistoryNotice.current(
            isRecordingOn: true, isIntegrationOn: true, installError: Self.error, activeStatus: nil
        ) == unavailable)
        #expect(CommandHistoryNotice.current(
            isRecordingOn: true, isIntegrationOn: true, activeStatus: .unavailable(Self.error)
        ) == unavailable)
        #expect(CommandHistoryNotice.current(
            isRecordingOn: true, isIntegrationOn: true, installError: Self.error, activeStatus: .active
        ) == unavailable, "a tab opened before the failure cannot hide it")
        #expect(CommandHistoryNotice.current(
            isRecordingOn: false, isIntegrationOn: true, installError: Self.error, activeStatus: nil
        ) == .recordingOff)
        #expect(CommandHistoryNotice.current(
            isRecordingOn: true, isIntegrationOn: false, installError: Self.error, activeStatus: nil
        ) == .integrationOff, "turned off in Settings is still .off")
        #expect(CommandHistoryNotice.current(isRecordingOn: true, isIntegrationOn: true, activeStatus: .off)
            == .integrationOff)
    }

    /// The whole note, the error's own message included, is in the view's language whatever the process's is
    /// (RV-REL3: the Vietnamese render showed the English error inside the Vietnamese note).
    @Test(arguments: [
        (
            "en",
            "Command history needs shell integration, which could not be set up: "
                + "Kite could not write the shell integration files in “zsh”."
        ),
        (
            "vi",
            "Lịch sử lệnh cần tích hợp shell, nhưng không thể thiết lập: "
                + "Kite không ghi được các tệp tích hợp shell vào “zsh”."
        ),
    ])
    func theNotesTextCarriesTheError(language: String, note: String) {
        let locale = Locale(identifier: language)
        let text = CommandHistoryText.notice(
            .integrationUnavailable(Self.error), bundle: LocalizedBundle.bundle(for: locale), locale: locale
        )
        #expect(text == note)
    }

    @Test func theCardShowsTheNote() {
        let fixture = WorkspaceFixture()
        let workspace = fixture.makeWorkspace(project: Self.folder)
        defer { workspace.close() }
        workspace.commandHistory.installError = { Self.error }
        workspace.commandHistory.refreshNotice()
        #expect(workspace.commandHistory.notice == .integrationUnavailable(Self.error))
    }

    @Test func theSettingsHintShowsTheErrorWhileTheSwitchIsOn() {
        var installError: ShellIntegrationError?
        let viewModel = GeneralSettingsViewModel(store: store) { installError }
        #expect(viewModel.shellIntegrationError == nil)
        installError = Self.error
        viewModel.refresh()
        #expect(viewModel.shellIntegrationError == Self.error)
        #expect(GeneralSettingsViewModel(store: store) { Self.error }.shellIntegrationError == Self.error)
    }

    @Test(arguments: [
        ("en", "Not available in this run: Reason. New tabs start without it."),
        ("vi", "Không dùng được trong lần chạy này: Reason. Tab mới sẽ mở mà không có tích hợp shell."),
    ])
    func theHintsTextInBothLanguages(language: String, hint: String) throws {
        let bundle = try LocalizationBundle.bundle(for: language)
        let format = bundle.localizedString(
            forKey: "settings.general.shellIntegration.unavailable %@", value: nil, table: "Settings"
        )
        #expect(String(format: format, "Reason.") == hint)
    }
}
