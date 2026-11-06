import EditorKit
import Testing

struct DiffHunkNavigatorTests {
    private let rows = [0, 10, 25]

    @Test func nextIsTheFirstHeaderBelow() {
        #expect(DiffHunkNavigator.target(hunkRows: rows, from: 0, direction: .next) == 10)
        #expect(DiffHunkNavigator.target(hunkRows: rows, from: 12, direction: .next) == 25)
    }

    @Test func previousIsTheLastHeaderAbove() {
        #expect(DiffHunkNavigator.target(hunkRows: rows, from: 25, direction: .previous) == 10)
        #expect(DiffHunkNavigator.target(hunkRows: rows, from: 12, direction: .previous) == 10)
    }

    @Test func thereIsNoWrapAround() {
        #expect(DiffHunkNavigator.target(hunkRows: rows, from: 25, direction: .next) == nil)
        #expect(DiffHunkNavigator.target(hunkRows: rows, from: 0, direction: .previous) == nil)
        #expect(DiffHunkNavigator.target(hunkRows: [], from: 0, direction: .next) == nil)
    }
}
