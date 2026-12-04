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
        ProjectPickerViewModel(
            store: store,
            picker: picker,
            validator: FakeFolderValidator(directories: [projectA, projectB], files: [file]),
            appName: "KiteTest",
            logger: Logger(subsystem: "kite.tests", category: "ProjectPickerViewModelTests")
        )
    }

    @Test func openViaPickerReturnsTheProjectAndPersistsRecents() async {
        store.set([projectB], for: AppSettings.recentProjects)
        picker.result = projectA
        let viewModel = makeViewModel()
        let project = await viewModel.openFolderFromPicker(reportingTo: nil)
        #expect(picker.pickCount == 1)
        #expect(project == Project(url: projectA))
        #expect(viewModel.windowTitle == "KiteTest")
        #expect(viewModel.recentItems.map(\.url) == [projectA, projectB])
        #expect(store.value(for: AppSettings.recentProjects) == [projectA, projectB])
        #expect(!store.hasValue(for: AppSettings.lastOpenedProject))
        #expect(viewModel.error == nil)
    }

    @Test func successfulOpenRecordsRecentsAndReturnsTheCanonicalProject() async {
        let canonical = URL(filePath: "/real/a", directoryHint: .isDirectory)
        let viewModel = ProjectPickerViewModel(
            store: store,
            picker: picker,
            validator: CanonicalizingFolderValidator(canonical: [projectA: canonical]),
            appName: "KiteTest",
            logger: Logger(subsystem: "kite.tests", category: "ProjectPickerViewModelTests")
        )
        let project = await viewModel.open(projectA, reportingTo: nil)
        #expect(project == Project(url: canonical))
        #expect(store.value(for: AppSettings.recentProjects) == [canonical])
        #expect(viewModel.recentItems == [RecentProjectItem(url: canonical, isAvailable: true)])
    }

    @Test func pickerCancelChangesNothing() async {
        store.set([projectB], for: AppSettings.recentProjects)
        let viewModel = makeViewModel()
        let project = await viewModel.openFolderFromPicker(reportingTo: nil)
        #expect(picker.pickCount == 1)
        #expect(project == nil)
        #expect(viewModel.error == nil)
        #expect(store.value(for: AppSettings.recentProjects) == [projectB])
    }

    @Test func openingMissingPathShowsNotFoundAndKeepsRecents() async {
        store.set([projectB], for: AppSettings.recentProjects)
        let viewModel = makeViewModel()
        let project = await viewModel.open(missing, reportingTo: nil)
        #expect(project == nil)
        #expect(viewModel.error == .notFound(path: missing.path(percentEncoded: false)))
        #expect(viewModel.errorMessage?.isEmpty == false)
        #expect(store.value(for: AppSettings.recentProjects) == [projectB])
        #expect(viewModel.recentItems.map(\.url) == [projectB])
    }

    @Test func openFailureWithAReporterGoesToThatReporterOnly() async throws {
        let viewModel = makeViewModel()
        let reporter = WorkspaceErrorReporter()
        let project = await viewModel.open(missing, reportingTo: reporter)
        #expect(project == nil)
        let message = try #require(reporter.message)
        #expect(message == ProjectOpenError.notFound(path: missing.path(percentEncoded: false)).errorDescription)
        #expect(viewModel.error == nil)
        #expect(viewModel.bannerMessage == nil)
    }

    @Test func openFailureWithoutAReporterGoesToTheWelcomeBanner() async {
        let viewModel = makeViewModel()
        _ = await viewModel.openRecent(RecentProjectItem(url: missing, isAvailable: false), reportingTo: nil)
        #expect(viewModel.error == .notFound(path: missing.path(percentEncoded: false)))
        #expect(viewModel.bannerMessage == viewModel.errorMessage)
    }

    @Test func openingRegularFileShowsNotADirectory() async {
        let viewModel = makeViewModel()
        let project = await viewModel.open(file, reportingTo: nil)
        #expect(project == nil)
        #expect(viewModel.error == .notADirectory(path: file.path(percentEncoded: false)))
        #expect(store.value(for: AppSettings.recentProjects) == [])
    }

    @Test func dismissErrorClearsIt() async {
        let viewModel = makeViewModel()
        _ = await viewModel.open(missing, reportingTo: nil)
        #expect(viewModel.error != nil)
        viewModel.dismissError()
        #expect(viewModel.error == nil)
        #expect(viewModel.errorMessage == nil)
    }

    @Test func successfulOpenClearsPreviousError() async {
        let viewModel = makeViewModel()
        _ = await viewModel.open(missing, reportingTo: nil)
        let project = await viewModel.open(projectA, reportingTo: nil)
        #expect(viewModel.error == nil)
        #expect(project == Project(url: projectA))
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
        _ = await viewModel.openRecent(item, reportingTo: nil)
        #expect(viewModel.error == .notFound(path: missing.path(percentEncoded: false)))
        #expect(store.value(for: AppSettings.recentProjects) == [missing])
    }

    /// AUDIT3 WL3: a recent folder deleted after launch is marked missing as soon as opening it fails (File > Open
    /// Recent disables it), without the Welcome window's check.
    @Test func aFailedOpenRecentMarksTheGoneFolderMissing() async throws {
        store.set([missing, projectA], for: AppSettings.recentProjects)
        let viewModel = makeViewModel()
        let item = try #require(viewModel.recentItems.first)
        #expect(item.isAvailable, "not checked yet: shown as available")
        _ = await viewModel.openRecent(item, reportingTo: nil)
        #expect(viewModel.recentItems == [
            RecentProjectItem(url: missing, isAvailable: false),
            RecentProjectItem(url: projectA, isAvailable: true),
        ])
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

    @Test func bannerShowsTheOpenFailureAndDismissesIt() async {
        let viewModel = makeViewModel()
        #expect(viewModel.bannerMessage == nil)
        _ = await viewModel.open(missing, reportingTo: nil)
        #expect(viewModel.bannerMessage != nil)
        #expect(viewModel.bannerMessage == viewModel.errorMessage)
        viewModel.dismissBanner()
        #expect(viewModel.bannerMessage == nil)
        #expect(viewModel.error == nil)
    }

    @Test func projectWindowWithAMissingFolderReportsToTheWelcomeBanner() async {
        store.set([projectB], for: AppSettings.recentProjects)
        let viewModel = makeViewModel()
        #expect(await viewModel.project(forWindow: projectA) == Project(url: projectA))
        #expect(await viewModel.project(forWindow: missing) == nil)
        #expect(viewModel.error == .notFound(path: missing.path(percentEncoded: false)))
        #expect(await viewModel.project(forWindow: nil) == nil)
        #expect(store.value(for: AppSettings.recentProjects) == [projectB]) // Recents untouched.
    }

    @Test func reportShowsTheErrorInTheWelcomeBanner() {
        let viewModel = makeViewModel()
        viewModel.report(.notADirectory(path: "/x"))
        #expect(viewModel.error == .notADirectory(path: "/x"))
        #expect(viewModel.bannerMessage != nil)
    }
}
