import CoreKit
import Foundation
@testable import Kite
import Testing

/// F3 (CROSSMODE 2026-12-05): after a relaunch the pane without the keyboard shows the tab it showed before the quit,
/// loaded, not its first tab and not the window-wide selection's Get Info. Stale records fall back to the pane's first
/// tab.
@MainActor
struct EditorOtherPaneRestoreTests {
    private typealias Fixture = EditorTabsFixture

    private func stored(_ fixture: Fixture) -> EditorTabsRecord? {
        EditorTabsRecord.record(for: Fixture.project, in: fixture.store.value(for: AppSettings.editorOpenTabs))
    }

    /// a, b on the left; c, d on the right with d shown; the keyboard on the left (a).
    private func splitWithSecondTabShownOnTheRight(_ store: FakeSettingsStore) async throws -> Fixture {
        let first = Fixture(store: store)
        await first.open(["a.swift", "b.swift", "c.swift", "d.swift"])
        try await first.tabs.moveToOtherPane(first.tab("c.swift").id)
        try await first.tabs.moveToOtherPane(first.tab("d.swift").id)
        try await first.tabs.activate(first.tab("a.swift").id)
        #expect(first.tabs.activeTab(in: .secondary)?.fileName == "d.swift")
        return first
    }

    @Test func theOtherPanesActiveTabIsWritten() async throws {
        let store = FakeSettingsStore()
        let first = try await splitWithSecondTabShownOnTheRight(store)
        let record = try #require(stored(first))
        #expect(record.otherActiveIndex.map { record.tabs[$0].url.lastPathComponent } == "d.swift")
        #expect(record.activeIndex.map { record.tabs[$0].url.lastPathComponent } == "a.swift")
    }

    @Test func eachPaneComesBackWithItsOwnActiveTabLoaded() async throws {
        let store = FakeSettingsStore()
        _ = try await splitWithSecondTabShownOnTheRight(store)

        let second = Fixture(store: store)
        await second.tabs.restore()
        #expect(second.active == "a.swift" && second.tabs.panes.focusedPane == .primary)
        let other = try #require(second.tabs.activeTab(in: .secondary))
        #expect(other.fileName == "d.swift", "the right pane's own active tab, not its first one")
        #expect(other.isLoaded, "the unfocused pane's tab is loaded, so its body is its file, not Get Info")
        #expect(other.editor.document != nil)
    }

    @Test func anOlderRecordWithoutTheOtherPaneFallsBackToItsFirstTab() async throws {
        let json = #"{"project":"file:///project","tabs":[],"activeIndex":0}"#
        let decoded = try JSONDecoder().decode(EditorTabsRecord.self, from: Data(json.utf8))
        #expect(decoded.otherActiveIndex == nil)

        let fixture = Fixture()
        fixture.store.set([record(otherActiveIndex: nil)], for: AppSettings.editorOpenTabs)
        await fixture.tabs.restore()
        #expect(fixture.tabs.activeTab(in: .secondary)?.fileName == "c.swift")
        #expect(fixture.tabs.activeTab(in: .secondary)?.isLoaded == true)
    }

    @Test(arguments: [9, 0, -1])
    func aStaleOtherPaneIndexFallsBackToThePanesFirstTab(index: Int) async {
        let fixture = Fixture()
        fixture.store.set([record(otherActiveIndex: index)], for: AppSettings.editorOpenTabs)
        await fixture.tabs.restore()
        #expect(fixture.active == "a.swift")
        #expect(fixture.tabs.activeTab(in: .secondary)?.fileName == "c.swift", "out of range or in the focused pane")
    }

    @Test func aMissingOtherPaneFileFallsBackToThePanesFirstTab() async {
        let fixture = Fixture()
        fixture.store.set([record(otherActiveIndex: 3)], for: AppSettings.editorOpenTabs)
        fixture.service.setFingerprint(.success(nil), for: Fixture.file("d.swift"))
        await fixture.tabs.restore()
        #expect(fixture.tabs.activeTab(in: .secondary)?.fileName == "c.swift")
    }

    /// a, b on the left (a active); c, d on the right.
    private func record(otherActiveIndex: Int?) -> EditorTabsRecord {
        let tabs = ["a.swift", "b.swift", "c.swift", "d.swift"].enumerated().map { offset, name in
            EditorTabRecord(url: Fixture.file(name), isPreview: false, isInSecondaryPane: offset >= 2 ? true : nil)
        }
        return EditorTabsRecord(
            project: Fixture.project, tabs: tabs, activeIndex: 0, otherActiveIndex: otherActiveIndex
        )
    }
}
