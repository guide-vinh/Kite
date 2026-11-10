import CoreFoundation
import CoreKit
import Foundation
@testable import Kite
import Testing

/// The hosted test app must never read or restore the developer's real settings (CLAUDE.md §8).
@MainActor
struct AppEnvironmentIsolationTests {
    private let underTest = [LaunchEnvironment.underTestKey: LaunchEnvironment.enabledValue]

    @Test func schemeSetsUnderTestVariable() {
        let value = ProcessInfo.processInfo.environment[LaunchEnvironment.underTestKey]
        #expect(value == LaunchEnvironment.enabledValue)
    }

    @Test func isolatedStoreDoesNotSeeRealDefaults() throws {
        let appID = try #require(Bundle.main.bundleIdentifier) as CFString
        let key = "kite.tests.isolation.\(UUID().uuidString)"
        let seeded = "seeded-\(UUID().uuidString)"
        defer {
            // Only this test's unique key is removed; no other key of the user's domain is touched.
            CFPreferencesSetAppValue(key as CFString, nil, appID)
            CFPreferencesAppSynchronize(appID)
        }
        CFPreferencesSetAppValue(key as CFString, seeded as CFString, appID)
        CFPreferencesAppSynchronize(appID)
        let control = CFPreferencesCopyAppValue(key as CFString, appID) as? String
        #expect(control == seeded)

        let environment = AppEnvironment(processEnvironment: underTest)
        #expect(environment.settingsStore is InMemorySettingsStore)
        let isolated = environment.settingsStore.value(for: SettingsKey<String?>(name: key, defaultValue: nil))
        #expect(isolated == nil)
    }

    /// Brief 29B round 2, requirement 2: the composition root under test cannot reach the real Trash.
    @Test func underTestTheTrashIsInert() async throws {
        let folder = FileManager.default.temporaryDirectory
            .appending(path: "kite-inert-trash-\(UUID().uuidString)", directoryHint: .isDirectory)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        defer {
            // Cleanup of the test's own temp folder; a failure must not mask the test result.
            try? FileManager.default.removeItem(at: folder)
        }
        let file = folder.appending(path: "keep.txt", directoryHint: .notDirectory)
        try Data("kept".utf8).write(to: file)
        let operations = AppEnvironment.fileOperations(
            isUnderTest: true, loggerFactory: LoggerFactory(subsystem: "kite.tests")
        )
        #expect(operations is InertTrashFileOperator)
        await #expect(throws: FileSystemError.permissionDenied(file)) {
            try await operations.moveToTrash(file, root: folder)
        }
        #expect(FileManager.default.fileExists(atPath: file.path(percentEncoded: false)))
    }

    @Test func underTestRestoresNothing() async throws {
        let folder = FileManager.default.temporaryDirectory
            .appending(path: "kite-isolation-\(UUID().uuidString)", directoryHint: .isDirectory)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        defer {
            // Best-effort cleanup of the temp folder; a failure here must not mask the test result.
            try? FileManager.default.removeItem(at: folder)
        }
        let environment = AppEnvironment(processEnvironment: underTest)
        environment.settingsStore.set([folder], for: AppSettings.openProjects)
        environment.settingsStore.set(folder, for: AppSettings.lastOpenedProject)
        #expect(environment.settingsStore.value(for: AppSettings.openProjects) == [folder])

        #expect(await environment.projectPicker.windowsToRestore().flatMap(\.projects) == [])
        #expect(environment.workspaces.isEmpty)
        #expect(environment.settingsStore.value(for: AppSettings.openProjects) == [folder])
    }

    /// The composition root's factory gives every project window its own workspace objects, including its own pane
    /// sizes (`WorkspaceLayoutViewModel`), while the settings store is shared.
    @Test func eachProjectWindowGetsItsOwnWorkspaceAndLayout() {
        let environment = AppEnvironment(processEnvironment: underTest)
        let projectA = Project(url: URL(filePath: "/kite-tests/a", directoryHint: .isDirectory))
        let projectB = Project(url: URL(filePath: "/kite-tests/b", directoryHint: .isDirectory))
        let workspaceA = environment.workspaces.workspace(for: projectA)
        let workspaceB = environment.workspaces.workspace(for: projectB)
        defer {
            environment.workspaces.close(projectA.url)
            environment.workspaces.close(projectB.url)
        }
        #expect(workspaceA !== workspaceB)
        #expect(workspaceA.layout !== workspaceB.layout)
        #expect(workspaceA.terminal !== workspaceB.terminal)
        #expect(workspaceA.tree !== workspaceB.tree)
        #expect(environment.workspaces.workspace(for: projectA) === workspaceA)

        // Dragging A's divider does not move B's.
        let widthB = workspaceB.layout.sidebarWidth
        #expect(widthB != Layout.sidebarMaxWidth)
        workspaceA.layout.updateSidebarWidth(Layout.sidebarMaxWidth)
        #expect(workspaceA.layout.sidebarWidth == Layout.sidebarMaxWidth)
        #expect(workspaceB.layout.sidebarWidth == widthB)
    }
}
