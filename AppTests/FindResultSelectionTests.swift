import CoreKit
import Foundation
@testable import Kite
import Testing

/// Moving the Find in Files selection over result lines (file headers are not selectable).
struct FindResultSelectionTests {
    private static let root = URL(filePath: "/p", directoryHint: .isDirectory)

    private static func match(_ path: String, _ line: Int) -> ContentSearchMatch {
        ContentSearchMatch(relativePath: path, line: line, column: 1, lineText: "foo", matchRanges: [0 ..< 3])
    }

    /// a.swift: lines 2, 7; b.swift: line 3; c.swift: lines 1, 9.
    private static let groups = FindResultGroup.groups(
        from: ContentSearchResult(
            matches: [match("a.swift", 2), match("a.swift", 7), match("b.swift", 3), match("c.swift", 1),
                      match("c.swift", 9)],
            isTruncated: false
        ),
        root: root
    )

    private static func id(_ path: String, _ line: Int) -> FindLineID {
        FindLineID(path: path, line: line)
    }

    @Test func linesListEveryResultLineInOrderAcrossFiles() {
        #expect(FindResultSelection.lines(in: Self.groups) == [
            Self.id("a.swift", 2), Self.id("a.swift", 7), Self.id("b.swift", 3), Self.id("c.swift", 1),
            Self.id("c.swift", 9),
        ])
    }

    @Test func downCrossesIntoTheNextFileSkippingItsHeader() {
        #expect(FindResultSelection.moved(Self.id("a.swift", 7), by: 1, in: Self.groups) == Self.id("b.swift", 3))
        #expect(FindResultSelection.moved(Self.id("b.swift", 3), by: -1, in: Self.groups) == Self.id("a.swift", 7))
        #expect(FindResultSelection.moved(Self.id("a.swift", 2), by: 3, in: Self.groups) == Self.id("c.swift", 1))
    }

    @Test func movingStopsAtTheEnds() {
        #expect(FindResultSelection.moved(Self.id("c.swift", 9), by: 1, in: Self.groups) == Self.id("c.swift", 9))
        #expect(FindResultSelection.moved(Self.id("a.swift", 2), by: -1, in: Self.groups) == Self.id("a.swift", 2))
    }

    @Test func withoutASelectionDownTakesTheFirstLineAndUpTheLast() {
        #expect(FindResultSelection.moved(nil, by: 1, in: Self.groups) == Self.id("a.swift", 2))
        #expect(FindResultSelection.moved(nil, by: -1, in: Self.groups) == Self.id("c.swift", 9))
        #expect(FindResultSelection.moved(Self.id("gone.swift", 1), by: 1, in: Self.groups) == Self.id("a.swift", 2))
        #expect(FindResultSelection.moved(Self.id("a.swift", 2), by: 1, in: []) == nil)
    }

    @Test func reconcilingKeepsAListedSelectionElseTakesTheFirstLine() {
        #expect(FindResultSelection.reconciled(Self.id("b.swift", 3), in: Self.groups) == Self.id("b.swift", 3))
        #expect(FindResultSelection.reconciled(Self.id("b.swift", 4), in: Self.groups) == Self.id("a.swift", 2))
        #expect(FindResultSelection.reconciled(nil, in: Self.groups) == Self.id("a.swift", 2))
        #expect(FindResultSelection.reconciled(Self.id("a.swift", 2), in: []) == nil)
    }

    @Test func matchFindsTheListedLine() {
        #expect(FindResultSelection.match(for: Self.id("c.swift", 9), in: Self.groups) == Self.match("c.swift", 9))
        #expect(FindResultSelection.match(for: Self.id("c.swift", 8), in: Self.groups) == nil)
        #expect(FindResultSelection.match(for: nil, in: Self.groups) == nil)
    }
}
