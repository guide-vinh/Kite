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

    @Test func underTestDoesNotRestoreLastProject() async throws {
        let folder = FileManager.default.temporaryDirectory
            .appending(path: "kite-isolation-\(UUID().uuidString)", directoryHint: .isDirectory)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        defer {
            // Best-effort cleanup of the temp folder; a failure here must not mask the test result.
            try? FileManager.default.removeItem(at: folder)
        }
        let environment = AppEnvironment(processEnvironment: underTest)
        environment.settingsStore.set(folder, for: AppSettings.lastOpenedProject)
        #expect(environment.settingsStore.value(for: AppSettings.lastOpenedProject) == folder)

        await environment.projectPicker.restoreLastProject()
        #expect(environment.projectPicker.workspace == nil)
    }
}
