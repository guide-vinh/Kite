import CoreKit
import EditorKit
import Foundation
@testable import Kite
import Testing

/// View > Markdown Preview per tab: only a Markdown tab can toggle it, the choice is per tab, remembered with the tabs
/// (an older record without it restores with the preview off, and a record without the preview is written as before)
/// and restored; a linked file opens through the workspace's entry point.
@MainActor
struct MarkdownPreviewToggleTests {
    private typealias Fixture = EditorTabsFixture
    private static let notes = Fixture.file("notes.md")
    private static let other = Fixture.file("other.md")

    private static func fixture(store: FakeSettingsStore = FakeSettingsStore()) -> Fixture {
        let fixture = Fixture(store: store)
        fixture.service.setText("# Notes\n\n[a](a.swift)\n", at: notes, fingerprint: FakeTextFileService.fingerprint(7))
        fixture.service.setText("# Other\n", at: other, fingerprint: FakeTextFileService.fingerprint(8))
        return fixture
    }

    private func stored(_ fixture: Fixture) -> EditorTabsRecord? {
        EditorTabsRecord.record(for: Fixture.project, in: fixture.store.value(for: AppSettings.editorOpenTabs))
    }

    @Test func onlyAMarkdownTabCanToggleThePreview() async {
        let fixture = Self.fixture()
        #expect(!fixture.tabs.canToggleMarkdownPreview, "no tab")
        await fixture.open(["a.swift"])
        #expect(!fixture.tabs.canToggleMarkdownPreview)
        fixture.tabs.toggleMarkdownPreviewOfActiveTab()
        #expect(fixture.tabs.activeTab?.markdownPreview == nil)
        await fixture.tabs.open(Self.notes, mode: .permanent)
        #expect(fixture.tabs.canToggleMarkdownPreview)
        #expect(!fixture.tabs.isMarkdownPreviewShown)
    }

    @Test func theToggleIsPerTabAndRemembered() async {
        let fixture = Self.fixture()
        await fixture.tabs.open(Self.notes, mode: .permanent)
        await fixture.tabs.open(Self.other, mode: .permanent)
        fixture.tabs.toggleMarkdownPreviewOfActiveTab()
        #expect(fixture.tabs.isMarkdownPreviewShown)
        #expect(stored(fixture)?.tabs.map(\.showsMarkdownPreview) == [nil, true])
        await fixture.tabs.open(Self.notes, mode: .permanent)
        #expect(!fixture.tabs.isMarkdownPreviewShown, "the other tab keeps its own choice")
        await fixture.tabs.open(Self.other, mode: .permanent)
        fixture.tabs.toggleMarkdownPreviewOfActiveTab()
        #expect(!fixture.tabs.isMarkdownPreviewShown)
        #expect(stored(fixture)?.tabs.map(\.showsMarkdownPreview) == [nil, nil])
    }

    @Test func thePreviewIsRestoredWithItsTab() async throws {
        let store = FakeSettingsStore()
        let first = Self.fixture(store: store)
        await first.tabs.open(Self.notes, mode: .permanent)
        first.tabs.toggleMarkdownPreviewOfActiveTab()
        let second = Self.fixture(store: store)
        await second.tabs.restore()
        let tab = try #require(second.tabs.activeTab)
        let preview = try #require(tab.markdownPreview)
        #expect(second.tabs.isMarkdownPreviewShown)
        #expect(await waitUntil {
            preview.content == .blocks([.heading(level: 1, text: "Notes", anchor: "notes"), .paragraph("[a](a.swift)")])
        })
    }

    @Test func olderRecordsDecodeWithThePreviewOffAndOffIsWrittenAsBefore() throws {
        let old = Data(#"{"url":"file:///project/src/notes.md","isPreview":false}"#.utf8)
        let record = try JSONDecoder().decode(EditorTabRecord.self, from: old)
        #expect(record.showsMarkdownPreview == nil)
        let written = try JSONEncoder().encode(EditorTabRecord(url: Self.notes, isPreview: false))
        #expect(!String(decoding: written, as: UTF8.self).contains("showsMarkdownPreview"))
    }

    @Test func aLinkedFileOpensThroughTheWorkspace() async throws {
        let fixture = Self.fixture()
        let opened = CallRecorder<URL>()
        fixture.tabs.onOpenLinkedFile = { opened.record($0) }
        await fixture.tabs.open(Self.notes, mode: .permanent)
        fixture.tabs.toggleMarkdownPreviewOfActiveTab()
        let preview = try #require(fixture.tabs.activeTab?.markdownPreview)
        try await preview.linkClicked(#require(URL(string: "a.swift")))?.value
        #expect(opened.values == [Fixture.file("a.swift").standardizedFileURL])
    }

    @Test func renamingAPreviewedFileToAnotherLanguageStopsAndDropsThePreview() async throws {
        let fixture = Self.fixture()
        await fixture.tabs.open(Self.notes, mode: .permanent)
        fixture.tabs.toggleMarkdownPreviewOfActiveTab()
        let preview = try #require(fixture.tabs.activeTab?.markdownPreview)
        fixture.tabs.renamed(from: Self.notes, to: Fixture.file("notes.swift"))
        #expect(fixture.tabs.activeTab?.markdownPreview == nil)
        #expect(preview.renderTask?.isCancelled == true)
        #expect(!fixture.tabs.canToggleMarkdownPreview)
        #expect(!fixture.tabs.isMarkdownPreviewShown)
        #expect(stored(fixture)?.tabs.map(\.showsMarkdownPreview) == [nil])
    }

    @Test func renamingToAnotherMarkdownNameKeepsThePreview() async {
        let fixture = Self.fixture()
        await fixture.tabs.open(Self.notes, mode: .permanent)
        fixture.tabs.toggleMarkdownPreviewOfActiveTab()
        fixture.tabs.renamed(from: Self.notes, to: Fixture.file("guide.markdown"))
        #expect(fixture.tabs.isMarkdownPreviewShown)
        #expect(stored(fixture)?.tabs.map(\.showsMarkdownPreview) == [true])
    }

    @Test func aRestoredPreviewFlagForAFileThatCannotPreviewIsDropped() async throws {
        let fixture = Self.fixture()
        let record = EditorTabsRecord(
            project: Fixture.project,
            tabs: [EditorTabRecord(url: Fixture.file("a.swift"), isPreview: false, showsMarkdownPreview: true)],
            activeIndex: 0
        )
        fixture.store.set([record], for: AppSettings.editorOpenTabs)
        await fixture.tabs.restore()
        let tab = try #require(fixture.tabs.activeTab)
        #expect(tab.markdownPreview == nil)
        await fixture.tabs.activate(tab.id)
        #expect(!fixture.tabs.isMarkdownPreviewShown)
        fixture.tabs.persist()
        #expect(stored(fixture)?.tabs.map(\.showsMarkdownPreview) == [nil])
    }
}
