@testable import EditorKit
import Foundation
import Testing

/// The find bar's matches as ranges: order, lookup per row, and wrapping.
struct DiffFindMatchesTests {
    private let matches = DiffFindMatches([
        NSRange(location: 30, length: 3), NSRange(location: 10, length: 3), NSRange(location: 20, length: 3),
    ])

    @Test func theNextMatchWrapsAround() {
        #expect(matches.first(atOrAfter: 0) == NSRange(location: 10, length: 3))
        #expect(matches.first(atOrAfter: 20) == NSRange(location: 20, length: 3))
        #expect(matches.first(atOrAfter: 31) == NSRange(location: 10, length: 3))
        #expect(DiffFindMatches().first(atOrAfter: 0) == nil)
    }

    @Test func containsOnlyExactMatches() {
        #expect(matches.contains(NSRange(location: 20, length: 3)))
        #expect(!matches.contains(NSRange(location: 20, length: 2)))
        #expect(!matches.contains(NSRange(location: 0, length: 0)))
    }

    @Test func overlappingFindsWhatTouchesARange() {
        #expect(Array(matches.overlapping(NSRange(location: 12, length: 9))) == [
            NSRange(location: 10, length: 3), NSRange(location: 20, length: 3),
        ])
        #expect(matches.overlapping(NSRange(location: 13, length: 7)).isEmpty)
        #expect(matches.overlapping(NSRange(location: 33, length: 5)).isEmpty)
    }

    @Test func emptyRangesAreNotMatches() {
        #expect(DiffFindMatches([NSRange(location: 4, length: 0)]).isEmpty)
    }
}
