import CoreKit
import Foundation
@testable import Kite
import Testing

/// Tabs remembered per project and restored when it opens; renames and Move to Trash reaching the tabs.
@MainActor
struct EditorTabsRestoreTests {
    private typealias Fixture = EditorTabsFixture

    private static func record(
        _ names: [String],
        preview: Set<String> = [],
        active: Int?,
        project: URL = Fixture.project
    ) -> EditorTabsRecord {
        EditorTabsRecord(
            project: project,
            tabs: names.map { EditorTabRecord(url: Fixture.file($0), isPreview: preview.contains($0)) },
            activeIndex: active
        )
    }

    private func stored(_ fixture: Fixture, project: URL = Fixture.project) -> EditorTabsRecord? {
        EditorTabsRecord.record(for: project, in: fixture.store.value(for: AppSettings.editorOpenTabs))
    }

    // MARK: Persist

    @Test func everyChangeIsWritten() async throws {
        let fixture = Fixture()
        await fixture.open(["a.swift", "b.swift"])
        await fixture.open(["c.swift"], mode: .preview)
        #expect(stored(fixture) == Self.record(["a.swift", "b.swift", "c.swift"], preview: ["c.swift"], active: 2))
        try await fixture.tabs.activate(fixture.tab("a.swift").id)
        #expect(stored(fixture)?.activeIndex == 0)
        try fixture.tabs.keepOpen(fixture.tab("c.swift").id)
        #expect(stored(fixture)?.tabs.last?.isPreview == false)
        try await fixture.tabs.close(fixture.tab("b.swift").id)
        #expect(stored(fixture) == Self.record(["a.swift", "c.swift"], active: 0))
        await fixture.tabs.closeActive()
        await fixture.tabs.closeActive()
        #expect(stored(fixture) == nil, "no tabs: the project's entry is removed")
    }

    // MARK: Restore

    @Test func restoreKeepsOrderPreviewAndActiveAndLoadsOnlyTheActiveTab() async {
        let fixture = Fixture()
        fixture.store.set(
            [Self.record(["a.swift", "b.swift", "c.swift"], preview: ["c.swift"], active: 1)],
            for: AppSettings.editorOpenTabs
        )
        await fixture.tabs.restore()
        #expect(fixture.strip == ["a.swift", "b.swift", "c.swift"])
        #expect(fixture.tabs.tabs.map(\.isPreview) == [false, false, true])
        #expect(fixture.active == "b.swift")
        #expect(fixture.service.loads == [Fixture.file("b.swift")], "only the active tab is loaded")
        #expect(fixture.selections.values == [Fixture.file("b.swift")], "the selection follows the active tab")
        #expect(fixture.tabs.tabs.map(\.isLoaded) == [false, true, false])

        await fixture.tabs.selectNextTab()
        #expect(fixture.tabs.activeEditor?.document?.buffer.text == "c.swift\n", "loaded on first activation")
    }

    @Test func restoreDropsMissingFilesAndRewritesTheEntry() async {
        let fixture = Fixture()
        fixture.service.setFingerprint(.success(nil), for: Fixture.file("a.swift"))
        fixture.store.set([Self.record(["a.swift", "b.swift"], active: 0)], for: AppSettings.editorOpenTabs)
        await fixture.tabs.restore()
        #expect(fixture.strip == ["b.swift"])
        #expect(fixture.active == "b.swift", "the active tab was dropped: the first restored tab")
        #expect(stored(fixture) == Self.record(["b.swift"], active: 0))
        #expect(fixture.errors.message == nil, "dropped silently")
    }

    @Test func restoreCapsTheNumberOfTabs() async {
        let fixture = Fixture()
        let names = (0 ..< Limits.maxRestoredEditorTabs + 5).map { "f\($0).swift" }
        for name in names {
            fixture.service.setText(name, at: Fixture.file(name), fingerprint: FakeTextFileService.fingerprint(1))
        }
        fixture.store.set([Self.record(names, active: 0)], for: AppSettings.editorOpenTabs)
        await fixture.tabs.restore()
        #expect(fixture.strip == Array(names.prefix(Limits.maxRestoredEditorTabs)))
        #expect(Limits.maxRestoredEditorTabs == 20)
    }

    @Test func restoreKeepsOnlyOnePreview() async {
        let fixture = Fixture()
        fixture.store.set(
            [Self.record(["a.swift", "b.swift"], preview: ["a.swift", "b.swift"], active: nil)],
            for: AppSettings.editorOpenTabs
        )
        await fixture.tabs.restore()
        #expect(fixture.tabs.tabs.map(\.isPreview) == [true, false])
        #expect(fixture.tabs.activeTabID == nil)
        #expect(fixture.service.loads.isEmpty)
    }

    @Test func projectsAreIsolated() async {
        let store = FakeSettingsStore()
        let other = URL(filePath: "/other", directoryHint: .isDirectory)
        let first = Fixture(store: store)
        await first.open(["a.swift"])
        let second = Fixture(project: other, store: store)
        await second.open(["b.swift", "c.swift"])

        let restoredFirst = Fixture(store: store)
        await restoredFirst.tabs.restore()
        #expect(restoredFirst.strip == ["a.swift"])
        let restoredSecond = Fixture(project: other, store: store)
        await restoredSecond.tabs.restore()
        #expect(restoredSecond.strip == ["b.swift", "c.swift"])
    }

    @Test func rememberedProjectsAreCappedOldestFirst() {
        var records: [EditorTabsRecord] = []
        let projects = (0 ... Limits.maxRememberedEditorTabProjects).map {
            URL(filePath: "/p\($0)", directoryHint: .isDirectory)
        }
        for project in projects {
            let record = Self.record(["a.swift"], active: 0, project: project)
            records = EditorTabsRecord.storing(record, in: records, limit: Limits.maxRememberedEditorTabProjects)
        }
        #expect(records.count == Limits.maxRememberedEditorTabProjects)
        #expect(records.first?.project == projects.last, "most recently written first")
        #expect(!records.contains { $0.project == projects.first }, "the oldest is dropped")
        #expect(Limits.maxRememberedEditorTabProjects == Limits.maxRecentProjects)
    }

    @Test func restoreRunsOnceAndYieldsToTabsOpenedMeanwhile() async {
        let fixture = Fixture()
        fixture.store.set([Self.record(["a.swift"], active: 0)], for: AppSettings.editorOpenTabs)
        await fixture.open(["b.swift"])
        await fixture.tabs.restore()
        #expect(fixture.strip == ["b.swift"])
        await fixture.tabs.restore()
        #expect(fixture.strip == ["b.swift"])
    }

    // MARK: Rename

    @Test func renamedFileIsFollowedKeepingTheDirtyBuffer() async throws {
        let fixture = Fixture()
        await fixture.open(["a.swift", "b.swift"])
        let tab = try fixture.tab("a.swift")
        let hosted = try fixture.type("x", into: "a.swift")
        defer { hosted.close() }
        let buffer = tab.editor.document?.buffer
        let renamed = Fixture.file("renamed.swift")
        fixture.tabs.renamed(from: Fixture.file("a.swift"), to: renamed)
        #expect(tab.url == renamed)
        #expect(tab.editor.document?.url == renamed)
        #expect(tab.editor.document?.buffer === buffer)
        #expect(tab.isDirty)
        #expect(stored(fixture)?.tabs.first?.url == renamed, "persisted")
    }

    @Test func renamedFolderRepointsTabsInsideIt() async throws {
        let fixture = Fixture()
        await fixture.open(["a.swift"])
        let tab = try fixture.tab("a.swift")
        let newFolder = URL(filePath: "/project/source", directoryHint: .isDirectory)
        fixture.tabs.renamed(from: Fixture.folder, to: newFolder)
        #expect(tab.url.path(percentEncoded: false) == "/project/source/a.swift")
        #expect(tab.editor.document?.url.path(percentEncoded: false) == "/project/source/a.swift")
    }

    /// The mapping itself is `MovedURL` (tested in `MovedURLTests`); here: a rename of a folder whose name only
    /// starts like the tab's folder leaves the tab alone, and a rename of the tab's file itself moves it.
    @Test func onlyRenamesAtOrAboveTheTabMoveIt() async throws {
        let fixture = Fixture()
        await fixture.open(["a.swift"])
        let tab = try fixture.tab("a.swift")
        let lookalike = URL(filePath: "/project/srcx", directoryHint: .isDirectory) // The tab is in `/project/src`.
        fixture.tabs.renamed(from: lookalike, to: URL(filePath: "/elsewhere", directoryHint: .isDirectory))
        #expect(tab.url == Fixture.file("a.swift"))
        #expect(!tab.isAtOrInside(lookalike))
        #expect(tab.isAtOrInside(Fixture.folder))
        fixture.tabs.renamed(from: Fixture.file("a.swift"), to: Fixture.file("b.swift"))
        #expect(tab.url == Fixture.file("b.swift"))
    }

    // MARK: Trash

    @Test func tabUnderATrashedFolderShowsTheDeletedNoticeAndKeepsItsText() async throws {
        let fixture = Fixture()
        await fixture.open(["a.swift"])
        let tab = try fixture.tab("a.swift")
        fixture.service.setFingerprint(.success(nil), for: Fixture.file("a.swift"))
        await fixture.tabs.trashed(Fixture.folder)
        #expect(tab.editor.document?.isDeletedOnDisk == true)
        #expect(tab.editor.document?.headerNotice == .deletedOnDisk)
        #expect(tab.editor.document?.buffer.text == "a.swift\n")
        #expect(fixture.strip == ["a.swift"])
    }

    /// Before a folder goes to the Trash: ONE question listing every dirty tab under it; clean tabs are not listed.
    @Test func trashingAFolderAsksOnceAboutEveryDirtyTabInsideIt() async throws {
        let fixture = Fixture()
        await fixture.open(["a.swift", "b.swift", "c.swift"])
        let hostedA = try fixture.type("x", into: "a.swift")
        let hostedC = try fixture.type("y", into: "c.swift")
        defer {
            hostedA.close()
            hostedC.close()
        }
        let cancelled = Task { await fixture.tabs.confirmTrashing(Fixture.folder) }
        #expect(await Poll.until { fixture.prompter.prompt != nil })
        #expect(fixture.prompter.prompt?.fileNames == ["a.swift", "c.swift"])
        #expect(fixture.prompter.prompt?.reason == .moveToTrash)
        fixture.prompter.answer(.cancel)
        #expect(await cancelled.value == false)

        let saved = Task { await fixture.tabs.confirmTrashing(Fixture.folder) }
        #expect(await Poll.until { fixture.prompter.prompt != nil })
        fixture.prompter.answer(.save)
        #expect(await saved.value)
        #expect(fixture.service.saves.map(\.url) == [Fixture.file("a.swift"), Fixture.file("c.swift")])
        #expect(await fixture.tabs.confirmTrashing(Fixture.folder), "nothing dirty left: no question")
    }
}
