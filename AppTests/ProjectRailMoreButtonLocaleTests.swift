import Foundation
@testable import Kite
import Testing

/// Review B m10: the overflowing rail's "+N" titles follow the view's locale (a Vietnamese render shows Vietnamese),
/// not only the process's language.
@MainActor
struct ProjectRailMoreButtonLocaleTests {
    @Test func theTitlesFollowTheLocale() {
        let vietnamese = Locale(identifier: "vi")
        let english = Locale(identifier: "en")
        #expect(ProjectRailMoreButton.expandedTitle(hiddenCount: 3, locale: vietnamese) == "3 dự án khác")
        #expect(ProjectRailMoreButton.expandedTitle(hiddenCount: 3, locale: english) == "3 more projects")
        #expect(ProjectRailMoreButton.expandedTitle(hiddenCount: 1, locale: english) == "1 more project")
        #expect(ProjectRailMoreButton.collapsedTitle(hiddenCount: 3, locale: vietnamese) == "+3")
    }
}
