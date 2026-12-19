import Foundation
@testable import Kite
import Testing

/// `TreeSelection` (TREEMULTI-A): ⌘-click, ⇧-click from the anchor, ⌘A, the refresh prune and the list's changes read
/// as those gestures. Rows: a b c d e under `/p`.
struct TreeSelectionTests {
    private let rows = ["a", "b", "c", "d", "e"].map { URL(filePath: "/p/\($0)", directoryHint: .notDirectory) }

    private func url(_ name: String) -> URL {
        URL(filePath: "/p/\(name)", directoryHint: .notDirectory)
    }

    private func set(_ names: String...) -> Set<URL> {
        Set(names.map(url))
    }

    @Test func commandClickAddsAndRemovesAndMovesTheAnchorNotThePrimary() {
        let picked = TreeSelection(single: url("b")).toggling(url("d"), rows: rows)
        #expect(picked.urls == set("b", "d"))
        #expect(picked.primary == url("b"))
        #expect(picked.anchor == url("d"))
        let dropped = picked.toggling(url("b"), rows: rows)
        #expect(dropped.urls == set("d"))
        #expect(dropped.primary == url("d"), "the primary left: the first remaining row takes over")
        #expect(dropped.toggling(url("d"), rows: rows) == TreeSelection())
    }

    @Test func shiftClickSelectsTheRowsFromTheAnchorEitherWay() {
        let start = TreeSelection(single: url("b"))
        let down = start.extending(to: url("d"), rows: rows)
        #expect(down.urls == set("b", "c", "d"))
        #expect(down.anchor == url("b"))
        #expect(down.primary == url("b"))
        #expect(down.extending(to: url("a"), rows: rows).urls == set("a", "b"), "the range is replaced, not grown")
        let fromAdded = start.toggling(url("e"), rows: rows).extending(to: url("c"), rows: rows)
        #expect(fromAdded.urls == set("c", "d", "e"), "⇧ extends from the last ⌘-clicked row")
        #expect(TreeSelection().extending(to: url("c"), rows: rows) == TreeSelection(single: url("c")))
    }

    @Test func selectAllTakesEveryVisibleRowAndKeepsThePrimary() {
        let all = TreeSelection(single: url("c")).selectingAll(rows)
        #expect(all.urls == Set(rows))
        #expect(all.primary == url("c"))
        #expect(TreeSelection().selectingAll(rows).primary == url("a"))
    }

    @Test func pruneDropsVanishedRowsAndMovesAVanishedPrimary() {
        let picked = TreeSelection(single: url("b")).toggling(url("d"), rows: rows).toggling(url("e"), rows: rows)
        let kept = picked.pruned(to: rows.filter { $0 != url("b") && $0 != url("e") })
        #expect(kept.urls == set("d"))
        #expect(kept.primary == url("d"))
        #expect(kept.anchor == url("d"))
        #expect(picked.pruned(to: []).urls.isEmpty)
    }

    @Test func listChangesAreReadAsTheGestureThatMakesThem() {
        let start = TreeSelection(single: url("b"))
        #expect(start.applying(set("b", "d"), rows: rows) == start.toggling(url("d"), rows: rows))
        #expect(start.applying(set("b", "c", "d"), rows: rows) == start.extending(to: url("d"), rows: rows))
        #expect(start.applying(Set(rows), rows: rows).primary == url("b"))
        #expect(start.applying(set("e"), rows: rows) == TreeSelection(single: url("e")), "a plain click")
        #expect(start.applying([], rows: rows) == TreeSelection())
        let shifted = start.applying(set("a", "b"), rows: rows)
        #expect(shifted.urls == set("a", "b"))
        #expect(shifted.anchor == url("b"))
        #expect(start.applying(set("b"), rows: rows) == start)
    }
}
