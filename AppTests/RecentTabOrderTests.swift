import Foundation
@testable import Kite
import Testing

/// Recent Files' order: the pure rule (`RecentTabOrder`) and the activation tracking of `EditorTabsViewModel`.
@MainActor
struct RecentTabOrderTests {
    @Test func notingMovesTheIDToTheFront() {
        #expect(RecentTabOrder.noting("b", in: ["a", "b", "c"]) == ["b", "a", "c"])
        #expect(RecentTabOrder.noting("d", in: ["a"]) == ["d", "a"])
    }

    @Test func theActiveTabComesSecondSoThePreviousTabIsFirst() {
        #expect(RecentTabOrder.recentFiles(activation: ["c", "a", "b"], strip: ["a", "b", "c"], active: "c")
            == ["a", "c", "b"])
    }

    @Test func closedTabsAreSkippedAndUnactivatedTabsFollowInStripOrder() {
        let order = RecentTabOrder.recentFiles(activation: ["x", "b"], strip: ["a", "b", "c"], active: "b")
        #expect(order == ["a", "b", "c"], "b is active, so the next one (a, first never-activated) leads")
        #expect(RecentTabOrder.recentFiles(activation: ["b"], strip: ["a", "b"], active: nil) == ["b", "a"])
        #expect(RecentTabOrder.recentFiles(activation: ["a"], strip: ["a"], active: "a") == ["a"])
        #expect(RecentTabOrder.recentFiles(activation: [String](), strip: [], active: nil).isEmpty)
    }

    @Test func tabsListPreviousTabFirstThenActiveThenOlder() async throws {
        let fixture = EditorTabsFixture()
        await fixture.open(["a.swift", "b.swift", "c.swift"])
        let names = { fixture.tabs.recentFiles.map(\.lastPathComponent) }
        #expect(names() == ["b.swift", "c.swift", "a.swift"])

        let first = try #require(fixture.tabs.tab(for: EditorTabsFixture.file("a.swift")))
        await fixture.tabs.activate(first.id)
        #expect(names() == ["c.swift", "a.swift", "b.swift"], "⌘E ↩ goes back to c")
    }

    @Test func closedTabsLeaveTheList() async throws {
        let fixture = EditorTabsFixture()
        await fixture.open(["a.swift", "b.swift", "c.swift"])
        let middle = try #require(fixture.tabs.tab(for: EditorTabsFixture.file("b.swift")))
        await fixture.tabs.remove([middle])
        #expect(fixture.tabs.recentFiles.map(\.lastPathComponent) == ["a.swift", "c.swift"])
        try await fixture.tabs.activate(#require(fixture.tabs.tabs.first).id)
        #expect(!fixture.tabs.activationOrder.contains(middle.id), "the next activation drops closed tabs")
    }
}
