import CoreKit
import EditorKit
import Foundation
@testable import Kite
import Testing

/// View > Soft Wrap per tab (step 44): the default from Settings > Editor, a toggle per tab, remembered with the tabs
/// and restored, and old records without it.
@MainActor
struct EditorSoftWrapTabTests {
    private typealias Fixture = EditorTabsFixture
    private static let palette = EditorPaletteMapping.palette(theme: .kiteSky, colorScheme: .light)

    private func wraps(_ tab: EditorTab) throws -> Bool {
        let document = try #require(tab.editor.document)
        return tab.editor.configuration(for: document, palette: Self.palette).wrapsLines
    }

    @Test func aTabFollowsTheDefaultUntilItIsToggled() async throws {
        let fixture = Fixture()
        await fixture.open(["a.swift"])
        let tab = try fixture.tab("a.swift")
        #expect(try !wraps(tab))
        tab.editor.appearance.editor.wrapsLinesByDefault = true
        #expect(try wraps(tab), "an untoggled tab follows the default live")
        fixture.tabs.toggleSoftWrapOfActiveTab()
        #expect(try !wraps(tab))
        #expect(!fixture.tabs.activeTabWrapsLines)
        tab.editor.appearance.editor.wrapsLinesByDefault = false
        tab.editor.appearance.editor.wrapsLinesByDefault = true
        #expect(try !wraps(tab), "a toggled tab keeps its own choice")
    }

    @Test func twoTabsWrapIndependently() async throws {
        let fixture = Fixture()
        await fixture.open(["a.swift", "b.swift"])
        fixture.tabs.toggleSoftWrapOfActiveTab() // b.swift is active.
        #expect(try wraps(fixture.tab("b.swift")))
        #expect(fixture.tabs.activeTabWrapsLines)
        try await fixture.tabs.activate(fixture.tab("a.swift").id)
        #expect(try !wraps(fixture.tab("a.swift")))
        #expect(!fixture.tabs.activeTabWrapsLines)
    }

    @Test func theChoiceIsRememberedAndRestored() async throws {
        let first = Fixture()
        await first.open(["a.swift", "b.swift"])
        first.tabs.toggleSoftWrapOfActiveTab()
        let stored = try #require(
            EditorTabsRecord.record(for: Fixture.project, in: first.store.value(for: AppSettings.editorOpenTabs))
        )
        #expect(stored.tabs.map(\.wrapsLines) == [nil, true])

        let second = Fixture(store: first.store)
        await second.tabs.restore()
        #expect(try second.tab("a.swift").editor.softWrapOverride == nil)
        #expect(try second.tab("b.swift").editor.softWrapOverride == true)
        #expect(try wraps(second.tab("b.swift")))
    }

    @Test func recordsWithoutTheFieldStillDecode() throws {
        let json = #"{"url":"file:///project/src/a.swift","isPreview":false}"#
        let record = try JSONDecoder().decode(EditorTabRecord.self, from: Data(json.utf8))
        #expect(record.url.path(percentEncoded: false) == Fixture.file("a.swift").path(percentEncoded: false))
        #expect(!record.isPreview)
        #expect(record.wrapsLines == nil)
        let encoded = try String(decoding: JSONEncoder().encode(record), as: UTF8.self)
        #expect(!encoded.contains("wrapsLines"), "a tab never toggled is written as before")
    }

    @Test func withoutATextDocumentTheToggleDoesNothing() {
        let fixture = Fixture()
        #expect(!fixture.tabs.canToggleSoftWrap)
        fixture.tabs.toggleSoftWrapOfActiveTab()
        #expect(!fixture.tabs.activeTabWrapsLines)
    }
}
