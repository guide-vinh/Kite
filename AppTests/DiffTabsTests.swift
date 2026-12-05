import CoreKit
import EditorKit
import Foundation
@testable import Kite
import Testing

/// Diff tabs in the one tab strip (ADR 0039).
@MainActor
struct DiffTabsTests {
    private let root = EditorTabsFixture.project

    private func fixture(store: FakeSettingsStore = FakeSettingsStore()) async
        -> (EditorTabsFixture, FakeGitDiffService)
    {
        let fixture = EditorTabsFixture(store: store)
        let service = FakeGitDiffService()
        await service.setResult(.success(DiffSample.oneLine))
        fixture.tabs.diffService = service
        return (fixture, service)
    }

    private func key(_ name: String, _ side: DiffTabSide = .unstaged) -> DiffTabKey {
        DiffTabKey(path: GitRepositoryPath("src/\(name)"), side: side)
    }

    private func open(
        _ fixture: EditorTabsFixture, _ name: String, _ side: DiffTabSide = .unstaged,
        mode: EditorTabsViewModel.OpenMode = .preview
    ) async {
        await fixture.tabs.openDiff(key(name, side), url: EditorTabsFixture.file(name), repository: root, mode: mode)
    }

    @Test func aPreviewDiffIsReplacedByTheNextOne() async {
        let (fixture, _) = await fixture()
        await open(fixture, "a.swift")
        await open(fixture, "b.swift")
        #expect(fixture.tabs.tabs.count == 1)
        #expect(fixture.tabs.activeTab?.diff?.key == key("b.swift"))
        #expect(fixture.tabs.activeTab?.isPreview == true)
    }

    @Test func aReplacedPreviewIsCancelled() async {
        let (fixture, service) = await fixture()
        await open(fixture, "a.swift")
        let old = fixture.tabs.activeTab?.diff
        await open(fixture, "b.swift")
        let before = await service.requests.count
        await old?.reload()
        #expect(await service.requests.count == before) // A cancelled tab never loads again.
    }

    @Test func closingATabCancelsItsLoad() async throws {
        let fixture = EditorTabsFixture(store: FakeSettingsStore())
        let service = ScriptedGitDiffService(results: [DiffSample.oneLine], held: [0])
        fixture.tabs.diffService = service
        let opening = Task {
            await open(fixture, "a.swift", mode: .permanent)
        }
        #expect(await Poll.until { await service.calls == 1 })
        let tab = try #require(fixture.tabs.tabs.first)
        #expect(await fixture.tabs.close(tab.id))
        #expect(await Poll.until { await service.cancelledCalls == 1 }, "the closed tab's load stopped")
        await service.release(0) // Were it not cancelled, this ends the load, so the test fails instead of hanging.
        await opening.value
        #expect(tab.diff?.content == .loading, "and nothing landed in it")
    }

    @Test func aPinnedDiffStays() async {
        let (fixture, _) = await fixture()
        await open(fixture, "a.swift")
        await open(fixture, "a.swift", mode: .permanent)
        #expect(fixture.tabs.activeTab?.isPreview == false)
        await open(fixture, "b.swift")
        #expect(fixture.tabs.tabs.count == 2)
    }

    @Test func oneTabPerFileAndSide() async {
        let (fixture, _) = await fixture()
        await open(fixture, "a.swift", mode: .permanent)
        await open(fixture, "a.swift", .staged, mode: .permanent)
        #expect(fixture.tabs.tabs.count == 2)
        await open(fixture, "a.swift", mode: .permanent)
        #expect(fixture.tabs.tabs.count == 2)
        #expect(fixture.tabs.activeTab?.diff?.key == key("a.swift"))
    }

    @Test func closingAndCommandWClose() async {
        let (fixture, _) = await fixture()
        await open(fixture, "a.swift", mode: .permanent)
        await open(fixture, "b.swift", mode: .permanent)
        let id = fixture.tabs.tabs[0].id
        #expect(await fixture.tabs.close(id))
        #expect(await fixture.tabs.closeActive())
        #expect(fixture.tabs.tabs.isEmpty)
    }

    /// DIFFRESTORE (ADR 2026-12-05 remember-diff-tabs, superseding ADR 0039's rule): the diff is remembered in its
    /// place and comes back active, once git is there.
    @Test func aDiffIsRememberedAndComesBackActiveAtRelaunch() async throws {
        let store = FakeSettingsStore()
        let (fixture, service) = await fixture(store: store)
        await fixture.open(["a.swift", "b.swift"])
        await open(fixture, "c.swift", mode: .permanent)
        let record = try #require(store.value(for: AppSettings.editorOpenTabs).first)
        #expect(record.tabs.map(\.url.lastPathComponent) == ["a.swift", "b.swift", "c.swift"])
        #expect(record.tabs.map { $0.diff != nil } == [false, false, true])
        #expect(record.activeIndex == 2)

        let relaunched = EditorTabsFixture(store: store)
        relaunched.tabs.diffService = service
        await relaunched.tabs.restore()
        #expect(relaunched.tabs.tabs.count == 3)
        #expect(relaunched.tabs.activeTab?.diff != nil)
    }

    @Test func aFileOpensItsOwnTabBesideItsDiff() async {
        let (fixture, _) = await fixture()
        await open(fixture, "a.swift", mode: .permanent)
        await fixture.tabs.open(EditorTabsFixture.file("a.swift"), mode: .permanent)
        #expect(fixture.tabs.tabs.count == 2)
        #expect(fixture.tabs.activeTab?.diff == nil)
        #expect(fixture.tabs.activeEditor?.document != nil)
    }

    @Test func switchingKeepsADirtyEditorAndNeverAsks() async throws {
        let (fixture, _) = await fixture()
        await fixture.open(["a.swift"])
        let editorTab = try #require(fixture.tabs.activeTab)
        let hosted = try fixture.type("x", into: "a.swift")
        defer { hosted.close() }
        #expect(editorTab.isDirty)
        await open(fixture, "b.swift", mode: .permanent)
        #expect(fixture.tabs.activeEditor == nil)
        await fixture.tabs.selectPreviousTab()
        #expect(fixture.tabs.activeTab?.id == editorTab.id)
        await fixture.tabs.selectNextTab()
        #expect(fixture.tabs.activeTab?.diff != nil)
        #expect(fixture.tabs.tabs[0].id == editorTab.id)
        #expect(await fixture.tabs.closeActive()) // A diff tab never asks.
        #expect(editorTab.isDirty)
    }

    @Test func recentFilesListFilesOnly() async {
        let (fixture, _) = await fixture()
        await fixture.open(["a.swift", "b.swift"])
        await open(fixture, "c.swift", mode: .permanent)
        #expect(fixture.tabs.recentFiles.map(\.lastPathComponent).sorted() == ["a.swift", "b.swift"])
    }

    @Test func aPreviewFileAndAPreviewDiffShareTheSlot() async {
        let (fixture, _) = await fixture()
        await fixture.tabs.open(EditorTabsFixture.file("a.swift"), mode: .preview)
        await open(fixture, "b.swift")
        #expect(fixture.tabs.tabs.count == 1)
        await fixture.tabs.open(EditorTabsFixture.file("c.swift"), mode: .preview)
        #expect(fixture.tabs.tabs.count == 1)
        #expect(fixture.tabs.activeTab?.diff == nil)
    }

    @Test func aRenameInTheTreeLeavesADiffAlone() async {
        let (fixture, _) = await fixture()
        await open(fixture, "a.swift", mode: .permanent)
        fixture.tabs.renamed(from: EditorTabsFixture.file("a.swift"), to: EditorTabsFixture.file("z.swift"))
        #expect(fixture.tabs.activeTab?.url == EditorTabsFixture.file("a.swift"))
    }

    @Test func diffStyleIsRemembered() async {
        let store = FakeSettingsStore()
        let (fixture, _) = await fixture(store: store)
        #expect(fixture.tabs.diffViewStyle == .unified)
        fixture.tabs.diffViewStyle = .split
        #expect(store.value(for: AppSettings.diffViewStyle) == .split)
        #expect(EditorTabsFixture(store: store).tabs.diffViewStyle == .split)
    }

    /// AUDIT3 DF4: two windows share the settings model; Split in one is the style of the other's diff tabs at once.
    @Test func diffStyleChangeReachesTheOtherWindow() {
        let store = FakeSettingsStore()
        let appearance = AppearanceSettingsViewModel(store: store, appearanceApplier: FakeAppearanceApplier())
        let first = EditorTabsFixture(store: store, appearance: appearance)
        let second = EditorTabsFixture(store: store, appearance: appearance)
        #expect(second.tabs.diffViewStyle == .unified)
        first.tabs.diffViewStyle = .split
        #expect(second.tabs.diffViewStyle == .split)
        #expect(store.value(for: AppSettings.diffViewStyle) == .split)
    }

    @Test func withoutGitNoDiffOpens() async {
        let fixture = EditorTabsFixture()
        await open(fixture, "a.swift")
        #expect(fixture.tabs.tabs.isEmpty)
    }

    @Test func theInfoButtonFollowsTheFile() async {
        let (fixture, _) = await fixture()
        await open(fixture, "a.swift")
        #expect(fixture.tabs.activeTab?.showsInfo == true)
        fixture.service.setFingerprint(.success(nil), for: EditorTabsFixture.file("b.swift"))
        await open(fixture, "b.swift")
        #expect(fixture.tabs.activeTab?.showsInfo == false)
    }

    @Test func theFindMenuSeesADiffsText() async {
        let (fixture, _) = await fixture()
        await open(fixture, "a.swift")
        #expect(fixture.tabs.activeDiffHasText)
    }
}
