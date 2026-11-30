import Foundation
@testable import Kite
import Testing

/// The project switcher's strings: every new key in English and Vietnamese (the shipped tables), and what VoiceOver
/// reads
/// for each row (project switcher spec §6, §7).
@MainActor
struct ProjectSwitcherStringsTests {
    private typealias Fixture = ProjectSwitcherFixture
    private static let expected: [String: (en: String, vi: String)] = [
        "projectSwitcher.placeholder": ("Switch to project…", "Chuyển sang dự án…"),
        "projectSwitcher.accessibility.field": ("Switch Project", "Chuyển dự án"),
        "projectSwitcher.section.open": ("Open Projects", "Dự án đang mở"),
        "projectSwitcher.section.recent": ("Recent Projects", "Dự án gần đây"),
        "projectSwitcher.row.current": ("current", "hiện tại"),
        "projectSwitcher.footer.switch": ("Switch", "Chuyển"),
        "projectSwitcher.footer.remove": ("Remove", "Xóa khỏi danh sách"),
        "projectSwitcher.accessibility.recent %@ %@": ("%1$@, recent project, %2$@", "%1$@, dự án gần đây, %2$@"),
        "projectSwitcher.accessibility.missing %@ %@": (
            "%1$@, folder not found, %2$@", "%1$@, không tìm thấy thư mục, %2$@"
        ),
        "projectSwitcher.accessibility.openHint": ("Opens this project", "Mở dự án này"),
    ]

    private func table(_ language: String) throws -> [String: String] {
        let path = try #require(Bundle.main.path(
            forResource: "Localizable", ofType: "strings", inDirectory: nil, forLocalization: language
        ))
        return try #require(NSDictionary(contentsOfFile: path) as? [String: String])
    }

    @Test func everyKeyHasEnglishAndVietnamese() throws {
        let english = try table("en")
        let vietnamese = try table("vi")
        for (key, value) in Self.expected {
            #expect(english[key] == value.en, "\(key)")
            #expect(vietnamese[key] == value.vi, "\(key)")
        }
        let shipped = Set(english.keys.filter { $0.hasPrefix("projectSwitcher.") })
        #expect(shipped == Set(Self.expected.keys), "no key without a test")
    }

    @Test(arguments: [("en", "Remove from Recent Projects"), ("vi", "Xóa khỏi Dự án gần đây")])
    func theReusedRemoveLabelIsThere(language: String, value: String) throws {
        #expect(try table(language)["recents.remove"] == value)
    }

    @Test func recentAndMissingLabels() throws {
        let bundle = try LocalizationBundle.bundle(for: "en")
        let vietnamese = try LocalizationBundle.bundle(for: "vi")
        let locale = Locale(identifier: "en")
        let recent = ProjectSwitcherRow(recent: RecentProjectItem(url: Fixture.site, isAvailable: true))
        let missing = ProjectSwitcherRow(recent: RecentProjectItem(url: Fixture.gone, isAvailable: false))
        #expect(ProjectSwitcherAccessibility.label(for: recent, bundle: bundle, locale: locale)
            == "kite-site, recent project, /Developer/kite-site")
        #expect(ProjectSwitcherAccessibility.label(for: missing, bundle: bundle, locale: locale)
            == "old-api, folder not found, /Developer/old-api")
        #expect(ProjectSwitcherAccessibility.label(for: missing, bundle: vietnamese, locale: Locale(identifier: "vi"))
            == "old-api, không tìm thấy thư mục, /Developer/old-api")
        #expect(ProjectSwitcherAccessibility.hint(for: recent, bundle: bundle, locale: locale) == "Opens this project")
        #expect(ProjectSwitcherAccessibility.hint(for: missing, bundle: bundle, locale: locale).isEmpty)
        #expect(ProjectSwitcherAccessibility.value(for: recent, shortcut: nil, bundle: bundle, locale: locale).isEmpty)
    }

    @Test func openRowsReadLikeTheRailPlusTheirKey() throws {
        let bundle = try LocalizationBundle.bundle(for: "en")
        let item = Fixture.item(Fixture.web, branch: "main", changes: 3)
        let open = ProjectSwitcherRow(openItem: item, isCurrent: false, shortcutSlot: 2)
        let current = ProjectSwitcherRow(openItem: item, isCurrent: true, shortcutSlot: 2)
        let locale = Locale(identifier: "en")
        #expect(ProjectSwitcherAccessibility.label(for: open, bundle: bundle, locale: locale) == "maple-web")
        #expect(ProjectSwitcherAccessibility.value(for: open, shortcut: "⌥⌘2", bundle: bundle, locale: locale)
            == "branch main, 3 uncommitted changes, ⌥⌘2")
        #expect(ProjectSwitcherAccessibility.value(for: current, shortcut: nil, bundle: bundle, locale: locale)
            == "current project, branch main, 3 uncommitted changes")
        #expect(ProjectSwitcherAccessibility.hint(for: open, bundle: bundle, locale: locale)
            == "Switches to this project")
        #expect(ProjectSwitcherAccessibility.hint(for: current, bundle: bundle, locale: locale) == "Current project")
    }
}
