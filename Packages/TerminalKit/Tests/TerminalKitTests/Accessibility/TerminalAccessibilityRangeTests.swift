import Foundation
@testable import TerminalKit
import Testing

/// Brief T18 fix round 1, item 9 (SEC-12): ranges from an accessibility client are converted without trapping.
struct TerminalAccessibilityRangeTests {
    @Test(arguments: [
        NSRange(location: Int.max - 1, length: 2),
        NSRange(location: 1, length: Int.max),
        NSRange(location: 0, length: -1),
        NSRange(location: -1, length: 1),
        NSRange(location: NSNotFound, length: 0),
        NSRange(location: NSNotFound, length: 5),
    ])
    func invalidRangeIsNil(_ range: NSRange) {
        #expect(TerminalAccessibilityRange.range(range) == nil)
    }

    @Test(arguments: [
        (NSRange(location: 2, length: 3), 2 ..< 5),
        (NSRange(location: 0, length: 0), 0 ..< 0),
        (NSRange(location: Int.max - 2, length: 1), Int.max - 2 ..< Int.max - 1),
    ])
    func validRangeIsKept(_ range: NSRange, expected: Range<Int>) {
        #expect(TerminalAccessibilityRange.range(range) == expected)
    }
}
