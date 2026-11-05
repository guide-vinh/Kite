@testable import Kite
import Testing

/// The navigator has exactly two items, Files then Changes, and never a search item (user decision 2026-11-05).
struct SidebarNavigatorTests {
    @Test func itemsAreExactlyFilesThenChanges() {
        #expect(SidebarNavigatorItem.allCases == [.files, .changes])
        #expect(SidebarNavigatorItem.allCases.map(\.tab) == [.files, .changes])
    }

    @Test func noItemShowsFindInFiles() {
        #expect(!SidebarNavigatorItem.allCases.map(\.tab).contains(.search))
        #expect(SidebarNavigatorItem.item(for: .search) == nil)
    }

    @Test func eachSidebarViewSelectsItsChip() {
        #expect(SidebarNavigatorItem.item(for: .files) == .files)
        #expect(SidebarNavigatorItem.item(for: .changes) == .changes)
    }

    /// Files fills its folder when selected; Changes has no fill variant (the accent colour marks it).
    @Test func glyphs() {
        #expect(SidebarNavigatorItem.files.symbolName(selected: false) == "folder")
        #expect(SidebarNavigatorItem.files.symbolName(selected: true) == "folder.fill")
        #expect(SidebarNavigatorItem.changes.symbolName(selected: false) == "arrow.triangle.branch")
        #expect(SidebarNavigatorItem.changes.symbolName(selected: true) == "arrow.triangle.branch")
    }
}
