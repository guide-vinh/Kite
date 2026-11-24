import Foundation
@testable import Kite
import Testing

/// UX2-28: under a cut list, "Type to filter N branches" only before a filter is typed; with one, how many of the
/// matches are shown.
struct BranchPopupLimitNoteTests {
    @Test func theNoteFollowsTheFilter() throws {
        let english = try LocalizationBundle.bundle(for: "en")
        let vietnamese = try LocalizationBundle.bundle(for: "vi")
        let locale = Locale(identifier: "en_US")
        #expect(BranchPopupText.limitNote(query: "", shown: 50, matches: 214, bundle: english, locale: locale)
            == "Type to filter 214 branches")
        #expect(BranchPopupText.limitNote(query: "feature/", shown: 50, matches: 120, bundle: english, locale: locale)
            == "Showing 50 of 120 matches")
        #expect(BranchPopupText.limitNote(query: "f", shown: 50, matches: 120, bundle: vietnamese)
            == "Đang hiện 50 trên 120 nhánh khớp")
    }
}
