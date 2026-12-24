@testable import LiveCheckCore
import Testing

/// HARNESS0120: rows of the Files tree below the visible part, and the time a new row takes.
struct TreeRowsTests {
    @Test
    func aTreeThatFitsIsNotScrolled() {
        #expect(TreeScroll.stops(rows: 22, visible: 22).isEmpty)
        #expect(TreeScroll.stops(rows: 3, visible: 22).isEmpty)
        #expect(TreeScroll.stops(rows: 5, visible: 0).isEmpty)
    }

    @Test(arguments: [(23, 22), (43, 22), (97, 22), (520, 22), (10, 1), (10, 2), (10, 3)])
    func everyRowIsWhollyVisibleAtSomeStop(rows: Int, visible: Int) {
        var seen: Set<Int> = []
        for stop in TreeScroll.stops(rows: rows, visible: visible) {
            #expect((0 ... 1).contains(stop))
            let top = stop * Double(rows - visible)
            let bottom = top + Double(visible)
            seen.formUnion((0 ..< rows).filter { Double($0) >= top - 0.001 && Double($0 + 1) <= bottom + 0.001 })
        }
        #expect(seen == Set(0 ..< rows))
    }

    @Test
    func theTimeIsTheChangeNotTheSearchAfterIt() {
        var arrival = TreeArrival(count: 97)
        let changed1 = arrival.note(count: 97, at: .milliseconds(20))
        #expect(!changed1)
        #expect(arrival.lastChange == nil)
        let changed2 = arrival.note(count: 98, at: .milliseconds(300))
        #expect(changed2)
        // The search ends at 900 ms with the number of rows unchanged.
        let changed3 = arrival.note(count: 98, at: .milliseconds(900))
        #expect(!changed3)
        #expect(arrival.lastChange == .milliseconds(300))
    }

    @Test
    func anotherRowBeforeItDoesNotMakeALateRowEarly() {
        var arrival = TreeArrival(count: 10)
        let changed4 = arrival.note(count: 11, at: .milliseconds(200))
        #expect(changed4)
        // The row itself came while the first one was being looked at.
        let changed5 = arrival.note(count: 12, at: .milliseconds(2600))
        #expect(changed5)
        #expect(arrival.lastChange == .milliseconds(2600))
    }

    private func look(
        rows: Int = 97, visible: Int = 22, canScroll: Bool = true, unnamed: Int = 0, rowsAfter: Int? = nil
    ) -> TreeLook<Int> {
        TreeLook(notFound: TreeSight(
            rows: rows, visible: visible, canScroll: canScroll, unnamed: unnamed, rowsAfter: rowsAfter ?? rows
        ))
    }

    @Test
    func aRowIsAbsentWhenEveryRowWasSeenWithItsName() {
        #expect(look().proves(isThere: false))
        #expect(!look().proves(isThere: true))
        #expect(look(rows: 5, visible: 5, canScroll: false).proves(isThere: false))
        #expect(!TreeLook.found(1).proves(isThere: false))
    }

    @Test
    func aTreeThatCannotBeScrolledProvesNoAbsence() {
        let unseen = look(canScroll: false)
        #expect(!unseen.proves(isThere: false))
        #expect(unseen.doubt?.contains("75 of 97 rows") == true)
        #expect(!look(visible: 0).proves(isThere: false))
    }

    @Test
    func aRowWithoutANameProvesNoAbsence() {
        #expect(!look(unnamed: 1).proves(isThere: false))
        #expect(!look(rows: 5, visible: 5, unnamed: 1).proves(isThere: false))
        #expect(!look(rowsAfter: 98).proves(isThere: false))
    }
}
