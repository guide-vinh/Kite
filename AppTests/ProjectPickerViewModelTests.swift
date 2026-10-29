import CoreKit
import Foundation
@testable import Kite
import os
import Testing

@MainActor
struct ProjectPickerViewModelTests {
    private let store = FakeSettingsStore()
    private let picker = FakeFolderPicker()
    private let projectA = URL(filePath: "/projects/a", directoryHint: .isDirectory)
    private let projectB = URL(filePath: "/projects/b", directoryHint: .isDirectory)
    private let missing = URL(filePath: "/projects/gone", directoryHint: .isDirectory)
    private let file = URL(filePath: "/projects/readme.md")

    private func makeViewModel() -> ProjectPickerViewModel {
        let fixture = WorkspaceFixture()
        return ProjectPickerViewModel(
            store: store,
            picker: picker,
            validator: FakeFolderValidator(directories: [projectA, projectB], files: [file]),
            appName: "KiteTest",
            logger: Logger(subsystem: "kite.tests", category: "ProjectPickerViewModelTests"),
            icons: FileIconStore(provider: FakeFileIconProvider()),
            makeWorkspace: { fixture.makeWorkspace(project: $0.url) }
        )
    }

    @Test func openViaPickerSetsProjectAndPersistsRecents() async {
        store.set([projectB], for: AppSettings.recentProjects)
        picker.result = projectA
        let viewModel = makeViewModel()
        await viewModel.openFolderFromPicker()
        #expect(picker.pickCount == 1)
        #expect(viewModel.currentProject == Project(url: projectA))
        #expect(viewModel.windowTitle == "a")
        #expect(viewModel.recentItems.map(\.url) == [projectA, projectB])
        #expect(store.value(for: AppSettings.recentProjects) == [projectA, projectB])
        #expect(store.value(for: AppSettings.lastOpenedProject) == projectA)
        #expect(viewModel.error == nil)
    }

    @Test func pickerCancelChangesNothing() async {
        store.set([projectB], for: AppSettings.recentProjects)
        let viewModel = makeViewModel()
        await viewModel.openFolderFromPicker()
        #expect(picker.pickCount == 1)
        #expect(viewModel.currentProject == nil)
        #expect(viewModel.windowTitle == "KiteTest")
        #expect(viewModel.error == nil)
        #expect(store.value(for: AppSettings.recentProjects) == [projectB])
        #expect(!store.hasValue(for: AppSettings.lastOpenedProject))
    }

    @Test func openingMissingPathShowsNotFoundAndKeepsRecents() async {
        store.set([projectB], for: AppSettings.recentProjects)
        let viewModel = makeViewModel()
        await viewModel.open(missing)
        #expect(viewModel.error == .notFound(path: missing.path(percentEncoded: false)))
        #expect(viewModel.errorMessage?.isEmpty == false)
        #expect(viewModel.currentProject == nil)
        #expect(store.value(for: AppSettings.recentProjects) == [projectB])
        #expect(viewModel.recentItems.map(\.url) == [projectB])
        #expect(!store.hasValue(for: AppSettings.lastOpenedProject))
    }

    @Test func openingRegularFileShowsNotADirectory() async {
        let viewModel = makeViewModel()
        await viewModel.open(file)
        #expect(viewModel.error == .notADirectory(path: file.path(percentEncoded: false)))
        #expect(viewModel.currentProject == nil)
        #expect(store.value(for: AppSettings.recentProjects) == [])
    }

    @Test func dismissErrorClearsIt() async {
        let viewModel = makeViewModel()
        await viewModel.open(missing)
        #expect(viewModel.error != nil)
        viewModel.dismissError()
        #expect(viewModel.error == nil)
        #expect(viewModel.errorMessage == nil)
    }

    @Test func successfulOpenClearsPreviousError() async {
        let viewModel = makeViewModel()
        await viewModel.open(missing)
        await viewModel.open(projectA)
        #expect(viewModel.error == nil)
        #expect(viewModel.currentProject == Project(url: projectA))
    }

    @Test func missingRecentIsMarkedUnavailable() async {
        store.set([missing, projectA], for: AppSettings.recentProjects)
        let viewModel = makeViewModel()
        await viewModel.refreshAvailability()
        #expect(viewModel.recentItems == [
            RecentProjectItem(url: missing, isAvailable: false),
            RecentProjectItem(url: projectA, isAvailable: true),
        ])
    }

    @Test func openingMissingRecentShowsNotFoundAndKeepsEntry() async throws {
        store.set([missing], for: AppSettings.recentProjects)
        let viewModel = makeViewModel()
        await viewModel.refreshAvailability()
        let item = try #require(viewModel.recentItems.first)
        await viewModel.openRecent(item)
        #expect(viewModel.error == .notFound(path: missing.path(percentEncoded: false)))
        #expect(store.value(for: AppSettings.recentProjects) == [missing])
    }

    @Test func removeRecentPersists() {
        store.set([projectA, projectB], for: AppSettings.recentProjects)
        let viewModel = makeViewModel()
        viewModel.removeRecent(projectA)
        #expect(viewModel.recentItems.map(\.url) == [projectB])
        #expect(store.value(for: AppSettings.recentProjects) == [projectB])
    }

    @Test func clearRecentsPersists() {
        store.set([projectA, projectB], for: AppSettings.recentProjects)
        let viewModel = makeViewModel()
        viewModel.clearRecents()
        #expect(viewModel.recentItems.isEmpty)
        #expect(!viewModel.hasRecentProjects)
        #expect(store.value(for: AppSettings.recentProjects) == [])
    }

    @Test func restoresExistingLastProjectOnLaunch() async {
        store.set(projectB, for: AppSettings.lastOpenedProject)
        let viewModel = makeViewModel()
        await viewModel.restoreLastProject()
        #expect(viewModel.currentProject == Project(url: projectB))
        #expect(viewModel.error == nil)
    }

    @Test func missingLastProjectShowsWelcomeWithoutError() async {
        store.set(missing, for: AppSettings.lastOpenedProject)
        let viewModel = makeViewModel()
        await viewModel.restoreLastProject()
        #expect(viewModel.currentProject == nil)
        #expect(viewModel.workspace == nil)
        #expect(viewModel.error == nil)
    }

    @Test func welcomeTitleContainsAppName() {
        #expect(makeViewModel().welcomeTitle.contains("KiteTest"))
    }

    @Test func bannerShowsTheOpenFailureAndDismissesIt() async {
        let viewModel = makeViewModel()
        #expect(viewModel.bannerMessage == nil)
        await viewModel.open(missing)
        #expect(viewModel.bannerMessage != nil)
        #expect(viewModel.bannerMessage == viewModel.errorMessage)
        viewModel.dismissBanner()
        #expect(viewModel.bannerMessage == nil)
        #expect(viewModel.error == nil)
    }

    @Test func bannerShowsTheWorkspaceErrorAndDismissesIt() async throws {
        let viewModel = makeViewModel()
        await viewModel.open(projectA)
        let workspace = try #require(viewModel.workspace)
        workspace.errors.report(FileInfoError.unreadable(path: "/projects/a/x"))
        let message = try #require(workspace.errorMessage)
        #expect(viewModel.bannerMessage == message)
        viewModel.dismissBanner()
        #expect(viewModel.bannerMessage == nil)
        #expect(workspace.errorMessage == nil)
    }

    @Test func openFailureWinsOverTheWorkspaceErrorAndIsDismissedFirst() async throws {
        let viewModel = makeViewModel()
        await viewModel.open(projectA)
        let workspace = try #require(viewModel.workspace)
        workspace.errors.report(FileInfoError.unreadable(path: "/projects/a/x"))
        await viewModel.open(missing)
        #expect(viewModel.bannerMessage == viewModel.errorMessage)
        viewModel.dismissBanner()
        #expect(viewModel.error == nil)
        #expect(viewModel.bannerMessage == workspace.errorMessage)
        #expect(viewModel.bannerMessage != nil)
    }
}
