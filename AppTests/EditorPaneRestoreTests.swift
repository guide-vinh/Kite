import CoreKit
import Foundation
@testable import Kite
import Testing

/// The split remembered per project (SPLIT, scenario B6–B7): each file tab's pane in the editor's record, the divider's
/// place in its own record, both written on every change and brought back when the project opens.
@MainActor
struct EditorPaneRestoreTests {
    private typealias Fixture = EditorTabsFixture

    private func stored(_ fixture: Fixture) -> EditorTabsRecord? {
        EditorTabsRecord.record(for: Fixture.project, in: fixture.store.value(for: AppSettings.editorOpenTabs))
    }

    private func names(_ fixture: Fixture, _ pane: EditorPane) -> [String] {
        fixture.tabs.tabs(in: pane).map(\.fileName)
    }

    @Test func thePaneOfEveryFileTabIsWritten() async throws {
        let fixture = Fixture()
        await fixture.open(["a.swift", "b.swift", "c.swift"])
        try await fixture.tabs.moveToOtherPane(fixture.tab("b.swift").id)
        // b goes to the end of the strip (the other pane's end), the focused pane's active tab.
        #expect(stored(fixture)?.tabs.map(\.url.lastPathComponent) == ["a.swift", "c.swift", "b.swift"])
        #expect(stored(fixture)?.tabs.map(\.isInSecondaryPane) == [nil, nil, true])
        #expect(stored(fixture)?.activeIndex == 2)
        try await fixture.tabs.moveToOtherPane(fixture.tab("b.swift").id)
        #expect(stored(fixture)?.tabs.map(\.isInSecondaryPane) == [nil, nil, nil], "unsplit: written as before")
    }

    @Test func anOlderRecordWithoutPanesRestoresUnsplit() throws {
        let json = #"{"url":"file:///project/src/a.swift","isPreview":false}"#
        let record = try JSONDecoder().decode(EditorTabRecord.self, from: Data(json.utf8))
        #expect(record.isInSecondaryPane == nil)
        let written = try String(decoding: JSONEncoder().encode(record), as: UTF8.self)
        #expect(!written.contains("isInSecondaryPane"), "a tab of the primary pane is written as before")
    }

    @Test func filesComeBackInTheirPanesWithTheDividerWhereItWas() async throws {
        let store = FakeSettingsStore()
        let first = Fixture(store: store)
        await first.open(["a.swift", "b.swift", "c.swift"])
        try await first.tabs.moveToOtherPane(first.tab("c.swift").id)
        first.tabs.setDividerFraction(0.3)
        try await first.tabs.activate(first.tab("a.swift").id) // The left pane has the keyboard, c stays shown.

        let second = Fixture(store: store)
        await second.tabs.restore()
        #expect(names(second, .primary) == ["a.swift", "b.swift"])
        #expect(names(second, .secondary) == ["c.swift"])
        #expect(second.active == "a.swift" && second.tabs.panes.focusedPane == .primary)
        #expect(second.tabs.activeTab(in: .secondary)?.fileName == "c.swift")
        #expect(second.tabs.panes.fraction == 0.3)
    }

    @Test func theDividerIsRememberedPerProjectAndClampedToTheArea() {
        let fixture = Fixture()
        fixture.tabs.setDividerFraction(1.4)
        #expect(fixture.tabs.panes.fraction == 1)
        fixture.tabs.setDividerFraction(0.25)
        let records = fixture.store.value(for: AppSettings.editorPaneFractions)
        #expect(EditorPaneFractionRecord.fraction(for: Fixture.project, in: records) == 0.25)
    }

    @Test func aPaneWhoseFilesAreGoneComesBackUnsplit() async throws {
        let store = FakeSettingsStore()
        let first = Fixture(store: store)
        await first.open(["a.swift", "b.swift"])
        try await first.tabs.moveToOtherPane(first.tab("b.swift").id)

        let second = Fixture(store: store)
        second.service.setFingerprint(.success(nil), for: Fixture.file("b.swift"))
        await second.tabs.restore()
        #expect(!second.tabs.isSplit)
        #expect(second.strip == ["a.swift"])
    }

    @Test func filesAllOnTheRightWaitForTheTerminalsOnTheLeft() async {
        let fixture = Fixture()
        fixture.store.set([EditorTabsRecord(
            project: Fixture.project,
            tabs: [EditorTabRecord(url: Fixture.file("a.swift"), isPreview: false, isInSecondaryPane: true)],
            activeIndex: 0
        )], for: AppSettings.editorOpenTabs)
        await fixture.tabs.restore()
        #expect(!fixture.tabs.isSplit, "no empty left pane while the terminals are not back yet")
        #expect(fixture.tabs.pendingSecondaryTabIDs.count == 1)
        fixture.tabs.restorePanes(ofTerminals: [], secondary: [])
        #expect(!fixture.tabs.isSplit, "no terminal came back: one pane")
        #expect(fixture.tabs.pendingSecondaryTabIDs.isEmpty)
    }

    @Test func aDiffTabInTheRightPaneComesBackThere() async throws {
        let store = FakeSettingsStore()
        let service = FakeGitDiffService()
        await service.setResult(.success(DiffSample.oneLine))
        let first = Fixture(store: store)
        first.tabs.diffService = service
        await first.open(["a.swift", "b.swift"])
        let key = DiffTabKey(path: GitRepositoryPath("src/a.swift"), side: .unstaged)
        await first.tabs.openDiff(key, url: Fixture.file("a.swift"), repository: Fixture.project, mode: .permanent)
        let diff = try #require(first.tabs.tabs.first { $0.diff != nil })
        await first.tabs.moveToOtherPane(diff.id)
        #expect(first.tabs.isSplit)

        let second = Fixture(store: store)
        second.tabs.diffService = service
        await second.tabs.restore()
        #expect(second.tabs.isSplit, "the diff tab fills the right pane again")
        #expect(names(second, .primary) == ["a.swift", "b.swift"])
        let restored = second.tabs.tabs(in: .secondary)
        #expect(restored.count == 1)
        #expect(restored.first?.diff?.key == key)
        #expect(restored.first?.diff?.key.side == .unstaged)
        #expect(restored.first?.diff?.repository == Fixture.project)
        #expect(second.tabs.activeTab?.diff != nil, "the diff was the active tab: it is again")
        #expect(second.tabs.panes.focusedPane == .secondary)
    }

    @Test func withoutGitADiffPaneNeverComesBackAsAnEmptySplit() async throws {
        let store = FakeSettingsStore()
        let first = Fixture(store: store)
        let service = FakeGitDiffService()
        await service.setResult(.success(DiffSample.oneLine))
        first.tabs.diffService = service
        await first.open(["a.swift", "b.swift"])
        let key = DiffTabKey(path: GitRepositoryPath("src/a.swift"), side: .unstaged)
        await first.tabs.openDiff(key, url: Fixture.file("a.swift"), repository: Fixture.project, mode: .permanent)
        let diff = try #require(first.tabs.tabs.first { $0.diff != nil })
        await first.tabs.moveToOtherPane(diff.id)

        let second = Fixture(store: store)
        second.tabs.resolveDiffService = { nil } // Not a repository, or git is missing.
        await second.tabs.restore()
        #expect(!second.tabs.isSplit, "no git: the diff is dropped, one pane, never an empty one")
        #expect(second.strip == ["a.swift", "b.swift"])
        #expect(second.tabs.tabs(in: .secondary).isEmpty)
    }
}
