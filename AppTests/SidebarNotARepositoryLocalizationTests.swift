import Foundation
@testable import Kite
import Testing

/// The sidebar's "Not a git repository" line: its key has a Vietnamese translation in the app's `Workspace` catalog,
/// and the line the workspace shows (`SidebarBranchLine(state:)` with its default bundle) resolves it through
/// `Bundle.main`'s catalog in the process language, as the sidebar's other model strings do, not through a literal.
struct SidebarNotARepositoryLocalizationTests {
    private static let key = "git.notARepository.title"
    private static let table = "Workspace"
    /// Returned by a lookup when the key is not in the table.
    private static let missing = "<missing>"

    @Test func vietnameseTranslationExistsAndDiffersFromEnglish() throws {
        let english = try Self.localized(language: "en")
        let vietnamese = try Self.localized(language: "vi")
        #expect(english == "Not a git repository")
        #expect(vietnamese == "Không phải kho git")
    }

    @Test func theWorkspacesLineResolvesThroughTheMainBundlesCatalog() throws {
        let line = try #require(SidebarBranchLine(state: .notARepository))
        let expected = Bundle.main.localizedString(forKey: Self.key, value: Self.missing, table: Self.table)
        #expect(expected != Self.missing)
        #expect(expected != Self.key)
        #expect(line.title == expected)
        #expect(line.accessibilityLabel == expected)
    }

    private static func localized(language: String) throws -> String {
        let bundle = try LocalizationBundle.bundle(for: language)
        return bundle.localizedString(forKey: key, value: missing, table: table)
    }
}
