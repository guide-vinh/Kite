import CoreKit
import Foundation
@testable import Kite
import os
import Testing

/// Launch restore: `ProjectPickerViewModel.windowsToRestore()` over the stored open projects (migrated into one
/// window).
@MainActor
struct ProjectRestoreTests {
    private let store = FakeSettingsStore()
    private let projectA = URL(filePath: "/projects/a", directoryHint: .isDirectory)
    private let projectB = URL(filePath: "/projects/b", directoryHint: .isDirectory)
    private let missing = URL(filePath: "/projects/gone", directoryHint: .isDirectory)

    private func makeViewModel(
        validator: any FolderValidating,
        restoresOpenProjects: Bool = true
    ) -> ProjectPickerViewModel {
        ProjectPickerViewModel(
            store: store,
            picker: FakeFolderPicker(),
            validator: validator,
            appName: "KiteTest",
            logger: Logger(subsystem: "kite.tests", category: "ProjectRestoreTests"),
            restoresOpenProjects: restoresOpenProjects
        )
    }

    private var validator: FakeFolderValidator {
        FakeFolderValidator(directories: [projectA, projectB])
    }

    @Test func returnsExistingStoredProjectsInOrder() async {
        store.set([projectB, projectA], for: AppSettings.openProjects)
        let viewModel = makeViewModel(validator: validator)
        #expect(await viewModel.windowsToRestore().flatMap(\.projects) == [projectB, projectA])
        #expect(store.value(for: AppSettings.openProjects) == [projectB, projectA])
        #expect(viewModel.error == nil)
    }

    @Test func dropsMissingProjectsSilentlyAndRewritesTheList() async {
        store.set([projectA, missing, projectB], for: AppSettings.openProjects)
        let viewModel = makeViewModel(validator: validator)
        #expect(await viewModel.windowsToRestore().flatMap(\.projects) == [projectA, projectB])
        #expect(store.value(for: AppSettings.openProjects) == [projectA, projectB])
        #expect(viewModel.error == nil)
    }

    @Test func returnsCanonicalURLs() async {
        let canonical = URL(filePath: "/real/a", directoryHint: .isDirectory)
        store.set([projectA], for: AppSettings.openProjects)
        let viewModel = makeViewModel(validator: CanonicalizingFolderValidator(canonical: [projectA: canonical]))
        #expect(await viewModel.windowsToRestore().flatMap(\.projects) == [canonical])
    }

    /// The same folder stored in two forms (e.g. `/tmp/x` and `/private/tmp/x`) restores ONE project window, and the
    /// rewritten list has no duplicate.
    @Test func sameFolderInTwoFormsRestoresOnce() async {
        let canonical = URL(filePath: "/real/a", directoryHint: .isDirectory)
        let alias = URL(filePath: "/alias/a", directoryHint: .isDirectory)
        store.set([projectA, alias, projectB], for: AppSettings.openProjects)
        let viewModel = makeViewModel(validator: CanonicalizingFolderValidator(
            canonical: [projectA: canonical, alias: canonical, projectB: projectB]
        ))
        #expect(await viewModel.windowsToRestore().flatMap(\.projects) == [canonical, projectB])
        #expect(store.value(for: AppSettings.openProjects) == [canonical, projectB])
    }

    @Test func migratesTheLegacyLastOpenedProjectOnce() async {
        store.set(projectB, for: AppSettings.lastOpenedProject)
        let viewModel = makeViewModel(validator: validator)
        #expect(await viewModel.windowsToRestore().flatMap(\.projects) == [projectB])
        #expect(store.value(for: AppSettings.openProjects) == [projectB])
        #expect(store.value(for: AppSettings.lastOpenedProject) == nil)

        // The next launch after the user closed every window: nothing is restored.
        store.set([], for: AppSettings.openProjects)
        #expect(await makeViewModel(validator: validator).windowsToRestore().flatMap(\.projects) == [])
    }

    @Test func storedOpenProjectsWinOverTheLegacyValue() async {
        store.set([projectA], for: AppSettings.openProjects)
        store.set(projectB, for: AppSettings.lastOpenedProject)
        #expect(await makeViewModel(validator: validator).windowsToRestore().flatMap(\.projects) == [projectA])
    }

    @Test func missingLegacyProjectRestoresNothingWithoutError() async {
        store.set(missing, for: AppSettings.lastOpenedProject)
        let viewModel = makeViewModel(validator: validator)
        #expect(await viewModel.windowsToRestore().flatMap(\.projects) == [])
        #expect(store.value(for: AppSettings.openProjects) == [])
        #expect(viewModel.error == nil)
    }

    @Test func disabledRestoringReturnsNothingAndReadsNothing() async {
        store.set([projectA], for: AppSettings.openProjects)
        let counting = CanonicalizingFolderValidator(canonical: [projectA: projectA])
        let viewModel = makeViewModel(validator: counting, restoresOpenProjects: false)
        #expect(await viewModel.windowsToRestore().flatMap(\.projects) == [])
        #expect(counting.validationCount == 0)
        #expect(store.value(for: AppSettings.openProjects) == [projectA])
    }

    @Test func runsOncePerAppRun() async {
        store.set([projectA], for: AppSettings.openProjects)
        let counting = CanonicalizingFolderValidator(canonical: [projectA: projectA])
        let viewModel = makeViewModel(validator: counting)
        #expect(await viewModel.windowsToRestore().flatMap(\.projects) == [projectA])
        #expect(await viewModel.windowsToRestore().flatMap(\.projects) == [])
        #expect(counting.validationCount == 1)
    }

    @Test func usesTheListStoredAtLaunchEvenIfAWindowRewroteIt() async {
        store.set([projectA, projectB], for: AppSettings.openProjects)
        let viewModel = makeViewModel(validator: validator)
        // The system restored A's window first; the registry wrote only A.
        store.set([projectA], for: AppSettings.openProjects)
        #expect(await viewModel.windowsToRestore().flatMap(\.projects) == [projectA, projectB])
    }
}
