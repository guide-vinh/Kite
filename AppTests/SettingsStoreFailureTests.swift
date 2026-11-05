import CoreKit
import Foundation
@testable import Kite
import os
import Testing

/// Both settings stores report unreadable stored values and unsaved values to their `onFailure` sink (F9), in
/// addition to logging them, and still return the key's default.
final class SettingsStoreFailureTests {
    private static let logger = Logger(subsystem: "kite.tests", category: "SettingsStoreFailureTests")
    private let suite: TemporaryDefaultsSuite
    private let recorder = SettingsErrorRecorder()

    init() throws {
        suite = try TemporaryDefaultsSuite()
    }

    deinit {
        suite.remove()
    }

    private func userDefaultsStore() -> UserDefaultsSettingsStore {
        UserDefaultsSettingsStore(defaults: suite.defaults, logger: Self.logger, onFailure: recorder.sink)
    }

    private func inMemoryStore() -> InMemorySettingsStore {
        InMemorySettingsStore(logger: Self.logger, onFailure: recorder.sink)
    }

    @Test func unreadableStoredValueReturnsTheDefaultAndIsReported() {
        suite.defaults.set(Data("not json".utf8), forKey: AppSettings.sidebarWidth.name)
        let store = userDefaultsStore()
        #expect(store.value(for: AppSettings.sidebarWidth) == Layout.sidebarDefaultWidth)
        #expect(recorder.errors == [.unreadable(key: AppSettings.sidebarWidth.name)])
    }

    @Test func readableAndMissingValuesReportNothing() {
        let store = userDefaultsStore()
        store.set(321.5, for: AppSettings.sidebarWidth)
        #expect(store.value(for: AppSettings.sidebarWidth) == 321.5)
        #expect(store.value(for: AppSettings.recentProjects) == [])
        #expect(recorder.errors.isEmpty)
    }

    @Test func encodeFailureIsReportedAsNotSavedAndStoresNothing() {
        let store = userDefaultsStore()
        store.set(UnencodableSetting(), for: UnencodableSetting.key)
        #expect(recorder.errors == [.notSaved(key: UnencodableSetting.key.name)])
        #expect(suite.defaults.data(forKey: UnencodableSetting.key.name) == nil)
    }

    @Test func inMemoryEncodeFailureIsReportedAsNotSaved() {
        let store = inMemoryStore()
        store.set(UnencodableSetting(), for: UnencodableSetting.key)
        #expect(recorder.errors == [.notSaved(key: UnencodableSetting.key.name)])
    }

    @Test func inMemoryUnreadableValueReturnsTheDefaultAndIsReported() {
        let store = inMemoryStore()
        // Stored as a list of URLs, read back as a number under the same name: the data cannot be decoded.
        let mistyped = SettingsKey<Double>(name: AppSettings.recentProjects.name, defaultValue: 7)
        store.set([URL(filePath: "/tmp/a")], for: AppSettings.recentProjects)
        #expect(store.value(for: mistyped) == 7)
        #expect(recorder.errors == [.unreadable(key: AppSettings.recentProjects.name)])
    }
}
