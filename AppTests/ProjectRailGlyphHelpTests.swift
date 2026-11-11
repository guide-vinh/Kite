import Foundation
@testable import Kite
import Testing

/// The rail's and the switcher's status glyph tooltips (brief 43 B3): each glyph of an expanded row and a switcher row
/// says what it means; a collapsed tile lists all its states in one tooltip. English and Vietnamese.
struct ProjectRailGlyphHelpTests {
    private static let url = URL(filePath: "/Developer/maple-web", directoryHint: .isDirectory)

    private func item(changes: Int = 0, terminal: Bool = false, claude: Bool = false, bell: Bool = false)
        -> ProjectRailItem
    {
        ProjectRailItem(
            url: Self.url,
            snapshot: ProjectRailSnapshot(branch: "main", changedFileCount: changes, hasBellMark: bell),
            terminal: ProjectTerminalStatus(isTerminalRunning: terminal, claude: claude ? .running : .none)
        )
    }

    private func language(_ code: String) throws -> (Bundle, Locale) {
        try (LocalizationBundle.bundle(for: code), Locale(identifier: code))
    }

    @Test func glyphsFollowTheDrawingOrderAndOnlyThoseThatApply() {
        #expect(ProjectRailGlyph.glyphs(for: item()).isEmpty)
        #expect(ProjectRailGlyph.glyphs(for: item(changes: 3, terminal: true, claude: true, bell: true))
            == [.dirty, .terminal, .claude, .bell])
        #expect(ProjectRailGlyph.glyphs(for: item(bell: true)) == [.bell])
    }

    @Test func eachGlyphSaysWhatItMeansInEnglish() throws {
        let (bundle, locale) = try language("en")
        let all = item(changes: 12, terminal: true, claude: true, bell: true)
        let texts = ProjectRailGlyph.glyphs(for: all).map { $0.help(for: all, bundle: bundle, locale: locale) }
        #expect(texts == ["12 uncommitted changes", "Terminal running", "Claude running", "Terminal bell rang"])
        #expect(ProjectRailGlyph.dirty.help(for: item(changes: 1), bundle: bundle, locale: locale)
            == "1 uncommitted change")
    }

    @Test func eachGlyphSaysWhatItMeansInVietnamese() throws {
        let (bundle, locale) = try language("vi")
        let all = item(changes: 12, terminal: true, claude: true, bell: true)
        let texts = ProjectRailGlyph.glyphs(for: all).map { $0.help(for: all, bundle: bundle, locale: locale) }
        #expect(texts == [
            "12 thay đổi chưa commit",
            "Terminal đang chạy",
            "Claude đang chạy",
            "Chuông terminal đã reo",
        ])
    }

    @Test func aCollapsedTileListsAllItsStatesOnePerLine() throws {
        let (bundle, locale) = try language("en")
        let help = ProjectRailGlyph.tileHelp(
            for: item(changes: 2, terminal: true, bell: true), bundle: bundle, locale: locale
        )
        #expect(help == "2 uncommitted changes\nTerminal running\nTerminal bell rang")
        #expect(ProjectRailGlyph.tileHelp(for: item(), bundle: bundle, locale: locale) == nil)
    }
}
