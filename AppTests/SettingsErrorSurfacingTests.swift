import CoreKit
import Foundation
@testable import Kite
import os
import Testing

/// A settings error reaches the project window's and the Welcome window's error banner (F9). A window's own error
/// stays first; dismissing the banner dismisses what it shows.
@MainActor
struct SettingsErrorSurfacingTests {
    private static let logger = Logger(subsystem: "kite.tests", category: "SettingsErrorSurfacingTests")
    private let center = SettingsErrorCenter()
    private let notSaved = SettingsError.notSaved(key: AppSettings.sidebarWidth.name)
    private let projectURL = URL(filePath: "/projects/a", directoryHint: .isDirectory)

    private func makeWorkspace() -> WorkspaceViewModel {
        let fixture = WorkspaceFixture()
        let loader = ShellEnvironmentLoader(provider: fixture.provider)
        let appearance = AppearanceSettingsViewModel(store: fixture.store, appearanceApplier: FakeAppearanceApplier())
        return WorkspaceViewModel(
            project: Project(url: projectURL),
            layout: WorkspaceLayoutViewModel(store: fixture.store, saveDebounce: .zero),
            environmentLoader: loader,
            services: fixture.services,
            terminal: TerminalTabsViewModel(
                loader: loader, sessionProvider: fixture.sessionProvider, appearance: appearance,
                projectRoot: projectURL, logger: Self.logger
            ),
            searchEverywhere: SearchEverywhereContext(
                actions: FakeMenuActionProvider(), settingsNavigation: SettingsNavigationViewModel()
            ),
            settingsErrors: center
        )
    }

    private func makePicker() -> ProjectPickerViewModel {
        ProjectPickerViewModel(
            store: FakeSettingsStore(),
            picker: FakeFolderPicker(),
            validator: FakeFolderValidator(directories: [projectURL], files: []),
            appName: "KiteTest",
            logger: Self.logger,
            icons: FileIconStore(provider: FakeFileIconProvider()),
            settingsErrors: center
        )
    }

    @Test func deliverOnTheMainActorReportsAtOnce() {
        center.deliver(notSaved)
        #expect(center.error == notSaved)
        #expect(center.message == notSaved.errorDescription)
        center.dismiss()
        #expect(center.error == nil)
        #expect(center.message == nil)
    }

    @Test func anUnreadableKeyIsShownOnceEvenWhenReadAgain() {
        let unreadable = SettingsError.unreadable(key: AppSettings.sidebarWidth.name)
        center.deliver(unreadable)
        #expect(center.error == unreadable)
        center.dismiss()
        center.deliver(unreadable)
        #expect(center.error == nil)
        center.deliver(notSaved)
        #expect(center.error == notSaved)
    }

    @Test func projectWindowBannerShowsTheSettingsErrorAndDismissesIt() {
        let workspace = makeWorkspace()
        #expect(workspace.errorMessage == nil)
        center.deliver(notSaved)
        #expect(workspace.errorMessage == notSaved.errorDescription)
        workspace.dismissError()
        #expect(workspace.errorMessage == nil)
        #expect(center.error == nil)
    }

    @Test func projectWindowErrorComesBeforeTheSettingsError() {
        let workspace = makeWorkspace()
        let ownError = ProjectOpenError.notFound(path: "/projects/gone")
        center.deliver(notSaved)
        workspace.errors.report(ownError)
        #expect(workspace.errorMessage == ownError.errorDescription)
        workspace.dismissError()
        #expect(workspace.errorMessage == notSaved.errorDescription)
        workspace.dismissError()
        #expect(workspace.errorMessage == nil)
    }

    @Test func welcomeBannerShowsTheSettingsErrorAndDismissesIt() {
        let picker = makePicker()
        #expect(picker.bannerMessage == nil)
        center.deliver(notSaved)
        #expect(picker.bannerMessage == notSaved.errorDescription)
        picker.dismissBanner()
        #expect(picker.bannerMessage == nil)
        #expect(center.error == nil)
    }

    @Test func welcomeOpenErrorComesBeforeTheSettingsError() {
        let picker = makePicker()
        let openError = ProjectOpenError.notADirectory(path: "/projects/readme.md")
        center.deliver(notSaved)
        picker.report(openError)
        #expect(picker.bannerMessage == openError.errorDescription)
        picker.dismissBanner()
        #expect(picker.bannerMessage == notSaved.errorDescription)
        picker.dismissBanner()
        #expect(picker.bannerMessage == nil)
    }

    @Test func appEnvironmentWiresTheStoreToEveryBanner() {
        let environment = AppEnvironment(
            processEnvironment: [LaunchEnvironment.underTestKey: LaunchEnvironment.enabledValue]
        )
        let workspace = environment.workspaces.workspace(for: Project(url: projectURL))
        environment.settingsStore.set(UnencodableSetting(), for: UnencodableSetting.key)
        let expected = SettingsError.notSaved(key: UnencodableSetting.key.name)
        #expect(environment.settingsErrors.error == expected)
        #expect(environment.projectPicker.bannerMessage == expected.errorDescription)
        #expect(workspace.errorMessage == expected.errorDescription)
    }
}
