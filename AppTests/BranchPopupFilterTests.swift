import CoreKit
import Foundation
@testable import Kite
import Testing

struct BranchPopupFilterTests {
    private static func branch(_ name: String) -> GitBranch {
        GitBranch(name: name, isCurrent: false, upstream: nil, lastCommitDate: .now, subject: "s", shortOID: "abc1234")
    }

    private let branches = ["fix/diff-gutter", "main", "Feature/Popup", "tính-năng"].map(Self.branch)

    @Test func anEmptyQueryKeepsEveryBranchInOrderWithoutHighlights() {
        let matches = BranchPopupFilter.matches(branches, query: "")
        #expect(matches.map(\.branch.name) == branches.map(\.name))
        let highlights = matches.flatMap(\.highlights)
        #expect(highlights.isEmpty)
    }

    @Test func theSubstringIsFoundAnywhereAndCaseIsIgnored() {
        #expect(BranchPopupFilter.matches(branches, query: "POP").map(\.branch.name) == ["Feature/Popup"])
        #expect(BranchPopupFilter.matches(branches, query: "diff").map(\.branch.name) == ["fix/diff-gutter"])
    }

    @Test func aSubstringThatIsOnlyAFuzzyMatchDoesNotCount() {
        #expect(BranchPopupFilter.matches(branches, query: "mn").isEmpty)
    }

    @Test func theHighlightIsTheMatchInUTF16Offsets() {
        #expect(BranchPopupFilter.highlights(of: "DI", in: "fix/diff") == [4 ..< 6])
        // "ă" and "í" are one UTF-16 unit each here; the offsets count from the string's start.
        #expect(BranchPopupFilter.highlights(of: "năng", in: "tính-năng") == [5 ..< 9])
        #expect(BranchPopupFilter.highlights(of: "zzz", in: "main") == nil)
    }

    @Test func theListsOrderIsKept() {
        let names = ["b/one", "a/one", "c/one"]
        #expect(BranchPopupFilter.matches(names.map(Self.branch), query: "one").map(\.branch.name) == names)
    }
}
