@testable import EditorKit
import Testing

struct DiffRowGeometryTests {
    private let geometry = DiffRowGeometry(rowCount: 6, hunkRows: [0, 3], rowHeight: 19, hunkHeight: 24)

    @Test func topsAddHunkHeights() {
        #expect(geometry.top(ofRow: 0) == 0)
        #expect(geometry.top(ofRow: 1) == 24)
        #expect(geometry.top(ofRow: 3) == 62)
        #expect(geometry.top(ofRow: 4) == 86)
        #expect(geometry.totalHeight == 124)
    }

    @Test func heightsFollowTheKind() {
        #expect(geometry.height(ofRow: 3) == 24)
        #expect(geometry.height(ofRow: 4) == 19)
    }

    @Test func rowAtIsTheInverseOfTop() {
        for row in 0 ..< 6 {
            #expect(geometry.row(at: geometry.top(ofRow: row)) == row)
            #expect(geometry.row(at: geometry.top(ofRow: row) + 1) == row)
        }
        #expect(geometry.row(at: -5) == 0)
        #expect(geometry.row(at: 10000) == 5)
    }

    @Test func aRangeCoversThePartlyVisibleRows() {
        #expect(geometry.rows(from: 30, to: 50) == 1 ..< 3)
        #expect(geometry.rows(from: 10, to: 10).isEmpty)
    }

    @Test func noRowsNoRange() {
        let empty = DiffRowGeometry(rowCount: 0, hunkRows: [], rowHeight: 19, hunkHeight: 24)
        #expect(empty.rows(from: 0, to: 100).isEmpty)
        #expect(empty.totalHeight == 0)
    }
}
