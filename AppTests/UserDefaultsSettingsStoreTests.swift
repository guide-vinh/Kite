import CoreKit
import Foundation
@testable import Kite
import os
import Testing

/// Each test uses its own `UserDefaults` suite; the suite and its plist file are deleted afterwards.
final class UserDefaultsSettingsStoreTests {
    private let suite: TemporaryDefaultsSuite
    private let defaults: UserDefaults
    private let store: UserDefaultsSettingsStore

    init() throws {
        suite = try TemporaryDefaultsSuite()
        defaults = suite.defaults
        store = UserDefaultsSettingsStore(
            defaults: defaults,
            logger: Logger(subsystem: "kite.tests", category: "UserDefaultsSettingsStoreTests")
        )
    }

    deinit {
        suite.remove()
    }

    @Test func returnsDefaultsWhenNothingIsStored() {
        #expect(store.value(for: AppSettings.recentProjects) == [])
        #expect(store.value(for: AppSettings.lastOpenedProject) == nil)
        #expect(store.value(for: AppSettings.sidebarWidth) == Layout.sidebarDefaultWidth)
        #expect(store.value(for: AppSettings.bottomPanelHeight) == Layout.bottomPanelDefaultHeight)
        #expect(store.value(for: AppSettings.showHiddenFiles) == false)
        #expect(store.value(for: AppSettings.respectGitignore) == true)
        #expect(store.value(for: AppSettings.terminalFontName) == nil)
        #expect(store.value(for: AppSettings.terminalFontSize) == Layout.terminalDefaultFontSize)
    }

    /// The sidebar's Search segment is gone (step 25 round C2): a "search" stored by an earlier version reads as the
    /// default, Files, and a window opens with the sidebar's Files segment.
    @Test func aStoredSearchSidebarTabReadsAsFiles() throws {
        try defaults.set(JSONEncoder().encode("search"), forKey: AppSettings.sidebarToolWindow.name)
        #expect(store.value(for: AppSettings.sidebarToolWindow) == .files)
        store.set(SidebarTab.changes, for: AppSettings.sidebarToolWindow)
        #expect(store.value(for: AppSettings.sidebarToolWindow) == .changes)
    }

    /// Step 47 added the Run segment after Files and Changes: the values earlier versions stored read unchanged, and
    /// Run round-trips.
    @Test func storedSidebarTabsOfEarlierVersionsReadUnchanged() throws {
        try defaults.set(JSONEncoder().encode("files"), forKey: AppSettings.sidebarToolWindow.name)
        #expect(store.value(for: AppSettings.sidebarToolWindow) == .files)
        try defaults.set(JSONEncoder().encode("changes"), forKey: AppSettings.sidebarToolWindow.name)
        #expect(store.value(for: AppSettings.sidebarToolWindow) == .changes)
        store.set(SidebarTab.run, for: AppSettings.sidebarToolWindow)
        #expect(store.value(for: AppSettings.sidebarToolWindow) == .run)
        #expect(try JSONDecoder().decode(
            String.self, from: #require(defaults.data(forKey: AppSettings.sidebarToolWindow.name))
        ) == "run")
    }

    @Test func roundTripsURLList() {
        let urls = [URL(filePath: "/tmp/a b/", directoryHint: .isDirectory), URL(filePath: "/tmp/ü")]
        store.set(urls, for: AppSettings.recentProjects)
        #expect(store.value(for: AppSettings.recentProjects) == urls)
    }

    @Test func roundTripsOptionalURLIncludingBackToNil() {
        let url = URL(filePath: "/tmp/project", directoryHint: .isDirectory)
        store.set(url, for: AppSettings.lastOpenedProject)
        #expect(store.value(for: AppSettings.lastOpenedProject) == url)
        store.set(nil, for: AppSettings.lastOpenedProject)
        #expect(defaults.data(forKey: AppSettings.lastOpenedProject.name) != nil)
        #expect(store.value(for: AppSettings.lastOpenedProject) == nil)
    }

    @Test func roundTripsDouble() {
        store.set(321.5, for: AppSettings.sidebarWidth)
        #expect(store.value(for: AppSettings.sidebarWidth) == 321.5)
    }

    @Test func roundTripsBool() {
        store.set(false, for: AppSettings.respectGitignore)
        #expect(store.value(for: AppSettings.respectGitignore) == false)
        store.set(true, for: AppSettings.showHiddenFiles)
        #expect(store.value(for: AppSettings.showHiddenFiles) == true)
    }

    @Test func roundTripsOptionalString() {
        store.set("Menlo", for: AppSettings.terminalFontName)
        #expect(store.value(for: AppSettings.terminalFontName) == "Menlo")
        store.set(nil, for: AppSettings.terminalFontName)
        #expect(store.value(for: AppSettings.terminalFontName) == nil)
    }

    @Test func storesJSONDataUnderKeyName() throws {
        store.set(42.0, for: AppSettings.terminalFontSize)
        let data = try #require(defaults.data(forKey: AppSettings.terminalFontSize.name))
        #expect(try JSONDecoder().decode(Double.self, from: data) == 42.0)
    }

    @Test func corruptDataYieldsDefault() {
        defaults.set(Data("not json".utf8), forKey: AppSettings.sidebarWidth.name)
        defaults.set(Data("{\"x\":1}".utf8), forKey: AppSettings.recentProjects.name)
        #expect(store.value(for: AppSettings.sidebarWidth) == Layout.sidebarDefaultWidth)
        #expect(store.value(for: AppSettings.recentProjects) == [])
    }

    @Test func nonDataValueYieldsDefault() {
        defaults.set("a string", forKey: AppSettings.showHiddenFiles.name)
        #expect(store.value(for: AppSettings.showHiddenFiles) == false)
    }
}
