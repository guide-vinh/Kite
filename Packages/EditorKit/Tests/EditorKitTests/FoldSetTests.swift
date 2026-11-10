@testable import EditorKit
import Testing

/// The folded ranges of a document (step 44 item 5): union, lookups, and how edits move or drop folds.
struct FoldSetTests {
    @Test func hiddenIsTheUnionOfNestedFoldsAndKeepsTouchingFoldsApart() {
        let set = FoldSet(folds: [20 ..< 30, 5 ..< 15, 8 ..< 12, 15 ..< 18, 5 ..< 15])
        #expect(set.folds == [5 ..< 15, 8 ..< 12, 15 ..< 18, 20 ..< 30])
        #expect(set.hidden == [5 ..< 15, 15 ..< 18, 20 ..< 30])
    }

    @Test func lookupsFindTheHiddenRangeHoldingAnOffset() {
        let set = FoldSet(folds: [5 ..< 15, 20 ..< 30])
        #expect(set.hiddenRange(containing: 4) == nil)
        #expect(set.hiddenRange(containing: 5) == 5 ..< 15)
        #expect(set.hiddenRange(containing: 14) == 5 ..< 15)
        #expect(set.hiddenRange(containing: 15) == nil)
        #expect(set.isHidden(25))
        #expect(Array(set.hidden(intersecting: 0 ..< 6)) == [5 ..< 15])
        #expect(Array(set.hidden(intersecting: 15 ..< 20)).isEmpty)
        #expect(Array(set.hidden(intersecting: 10 ..< 21)) == [5 ..< 15, 20 ..< 30])
    }

    @Test func aCaretIsInsideAFoldOnlyStrictlyBetweenItsEnds() {
        let set = FoldSet(folds: [5 ..< 15, 8 ..< 12])
        #expect(set.folds(around: 5).isEmpty) // Right before the placeholder.
        #expect(set.folds(around: 15).isEmpty) // Right after it.
        #expect(set.folds(around: 6) == [5 ..< 15])
        #expect(set.folds(around: 10) == [5 ..< 15, 8 ..< 12])
        #expect(set.folds(around: 40).isEmpty)
    }

    @Test func anEditInsideOrTouchingAFoldDropsIt() {
        var set = FoldSet(folds: [5 ..< 15, 20 ..< 30])
        #expect(set.folds(touching: 15 ..< 15) == [5 ..< 15])
        #expect(set.folds(touching: 4 ..< 5) == [5 ..< 15])
        #expect(set.folds(touching: 16 ..< 19).isEmpty)
        let dropped = set.applyEdit(replacing: 10 ..< 11, newLength: 3)
        #expect(dropped == [5 ..< 15])
        #expect(set.folds == [22 ..< 32]) // The later fold moved by +2.
    }

    @Test func foldsBeforeAnEditStayAndFoldsAfterItMove() {
        var set = FoldSet(folds: [5 ..< 15, 20 ..< 30])
        #expect(set.applyEdit(replacing: 17 ..< 19, newLength: 0).isEmpty)
        #expect(set.folds == [5 ..< 15, 18 ..< 28])
        #expect(set.hidden == [5 ..< 15, 18 ..< 28])
        #expect(set.applyEdit(replacing: 0 ..< 0, newLength: 4).isEmpty)
        #expect(set.folds == [9 ..< 19, 22 ..< 32])
    }

    @Test func insertRemoveAndRemoveAll() {
        var set = FoldSet()
        #expect(set.isEmpty)
        set.insert([3 ..< 9, 3 ..< 9, 4 ..< 4])
        #expect(set.folds == [3 ..< 9]) // No duplicates, no empty fold.
        #expect(set.contains(3 ..< 9))
        set.insert([1 ..< 12])
        #expect(set.hidden == [1 ..< 12])
        set.remove([1 ..< 12])
        #expect(set.hidden == [3 ..< 9])
        set.removeAll()
        #expect(set.isEmpty)
        #expect(set.hidden.isEmpty)
    }
}
