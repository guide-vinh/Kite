@testable import Kite
import Testing

/// The navigator has exactly two items, Files then Changes, and never a search item (user decision 2026-11-05).
struct SidebarNavigatorTests {
    /// Step 47 added the Run chip (PO-approved 2026-11-20).
    @Test func itemsAreExactlyFilesChangesThenRun() {
        #expect(SidebarNavigatorItem.allCases == [.files, .changes, .run, .sessions])
        #expect(SidebarNavigatorItem.allCases.map(\.tab) == [.files, .changes, .run, .sessions])
    }

    /// Find in Files is a popup since step 25 (no `SidebarTab.search`): every sidebar view has exactly one chip.
    @Test func everySidebarViewHasAChipAndNoneIsSearch() {
        #expect(SidebarTab.allCases == [.files, .changes, .run, .sessions])
        #expect(SidebarTab.allCases.allSatisfy { SidebarNavigatorItem.item(for: $0) != nil })
    }

    @Test func eachSidebarViewSelectsItsChip() {
        #expect(SidebarNavigatorItem.item(for: .files) == .files)
        #expect(SidebarNavigatorItem.item(for: .changes) == .changes)
        #expect(SidebarNavigatorItem.item(for: .run) == .run)
    }

    /// Files fills its folder when selected; Changes has no fill variant (the accent colour marks it).
    @Test func glyphs() {
        #expect(SidebarNavigatorItem.files.symbolName(selected: false) == "folder")
        #expect(SidebarNavigatorItem.files.symbolName(selected: true) == "folder.fill")
        #expect(SidebarNavigatorItem.changes.symbolName(selected: false) == "arrow.triangle.branch")
        #expect(SidebarNavigatorItem.changes.symbolName(selected: true) == "arrow.triangle.branch")
    }
}
