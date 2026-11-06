import Foundation
@testable import Kite
import Testing

/// `ProjectSwitcherList` (project switcher spec §3, §4): the order, the filter, the highlights.
@MainActor
struct ProjectSwitcherListTests {
    private typealias Fixture = ProjectSwitcherFixture
    private static let open = [Fixture.kite, Fixture.web, Fixture.term].map { Fixture.item($0) }
    private static let recents = [
        RecentProjectItem(url: Fixture.site, isAvailable: true),
        RecentProjectItem(url: Fixture.gone, isAvailable: false),
    ]

    private func sections(
        open: [ProjectRailItem] = open,
        recents: [RecentProjectItem] = recents,
        current: URL = Fixture.kite,
        activation: ProjectActivationOrder = ProjectActivationOrder(),
        query: String = ""
    ) -> [ProjectSwitcherSection] {
        ProjectSwitcherList.sections(
            open: open, recents: recents, current: current, activation: activation, query: query
        )
    }

    private func names(_ section: ProjectSwitcherSection?) -> [String] {
        section?.rows.map(\.name) ?? []
    }

    @Test func emptyQueryListsOpenThenRecentsWithTheCurrentProjectLast() {
        let result = sections()
        #expect(result.map(\.kind) == [.open, .recent])
        #expect(names(result.first) == ["maple-web", "SwiftTerm", "Kite"])
        #expect(result.first?.rows.map(\.kind) == [.open, .open, .current])
        #expect(names(result.last) == ["kite-site", "old-api"])
        #expect(result.last?.rows.map(\.kind) == [.recent, .missing])
    }

    @Test func mostRecentlyActivatedComesFirstAndTheUnactivatedFollowInRailOrder() {
        var activation = ProjectActivationOrder()
        activation.activate(Fixture.term)
        activation.activate(Fixture.kite)
        let extra = Fixture.url("dotfiles")
        let result = sections(open: Self.open + [Fixture.item(extra)], activation: activation)
        #expect(names(result.first) == ["SwiftTerm", "maple-web", "dotfiles", "Kite"])
    }

    @Test func slotsFollowTheRailOrderNotTheListOrder() {
        var activation = ProjectActivationOrder()
        activation.activate(Fixture.term)
        let rows = sections(activation: activation).first?.rows ?? []
        #expect(rows.map(\.name) == ["SwiftTerm", "maple-web", "Kite"])
        #expect(rows.map(\.shortcutSlot) == [3, 2, 1], "as the rail's tiles show it")
    }

    @Test func aProjectPastTheEighthSlotHasNoKey() {
        let many = (1 ... 10).map { Fixture.item(Fixture.url("project\($0)")) }
        let rows = sections(open: many, current: many[0].url).first?.rows ?? []
        let ninth = rows.first { $0.name == "project9" }
        #expect(ninth?.shortcutSlot == nil)
        #expect(rows.first { $0.name == "project10" }?.shortcutSlot == 9)
    }

    @Test func filtersByName() {
        let result = sections(query: "swt")
        #expect(result.map(\.kind) == [.open])
        #expect(names(result.first) == ["SwiftTerm"])
    }

    @Test func filtersByPath() {
        let nested = URL(filePath: "/Volumes/Work/harbor/app", directoryHint: .isDirectory)
        let result = sections(recents: [RecentProjectItem(url: nested, isAvailable: true)], query: "volwork")
        #expect(result.map(\.kind) == [.recent])
        #expect(names(result.first) == ["app"])
        #expect(result.first?.rows.first?.pathHighlights.isEmpty == false, "the match is in the folder part")
        #expect(result.first?.rows.first?.nameHighlights.isEmpty == true)
    }

    @Test func bestMatchComesFirstInsideASectionAndTheCurrentProjectStaysByScore() {
        let result = sections(query: "kite")
        #expect(result.map(\.kind) == [.open, .recent])
        #expect(names(result.first) == ["Kite"])
        #expect(result.first?.rows.first?.kind == .current, "still tagged")
        #expect(names(result.last) == ["kite-site"])
        let ranked = sections(recents: [
            RecentProjectItem(url: Fixture.url("a-kit-e"), isAvailable: true),
            RecentProjectItem(url: Fixture.url("kite"), isAvailable: true),
        ], query: "kite")
        #expect(names(ranked.last) == ["kite", "a-kit-e"])
    }

    @Test func missingRowsMatchToo() {
        #expect(names(sections(query: "old").first) == ["old-api"])
    }

    @Test func sectionsHideWithoutRows() {
        #expect(sections(recents: []).map(\.kind) == [.open])
        #expect(sections(query: "zzz").isEmpty)
        #expect(sections(open: [Fixture.item(Fixture.kite)], recents: []).map(\.kind) == [.open])
    }

    @Test func aRecentThatIsOpenIsNeverListedTwice() {
        let sameFolder = URL(filePath: "/Developer/maple-web", directoryHint: .notDirectory)
        let result = sections(recents: Self.recents + [RecentProjectItem(url: sameFolder, isAvailable: true)])
        #expect(names(result.last) == ["kite-site", "old-api"])
    }

    @Test func unicodeEmojiAndSpacesInNames() {
        let names = ["Dự án Kite", "🚀 rocket app", "my project"]
        let recents = names.map { RecentProjectItem(url: Fixture.url($0), isAvailable: true) }
        #expect(self.names(sections(recents: recents, query: "dự").last) == ["Dự án Kite"])
        #expect(self.names(sections(recents: recents, query: "🚀").last) == ["🚀 rocket app"])
        #expect(self.names(sections(recents: recents, query: "my project").last) == ["my project"])
    }

    @Test func highlightsAreUTF16Ranges() throws {
        let recents = [RecentProjectItem(url: Fixture.url("🚀rocket"), isAvailable: true)]
        let row = try #require(sections(recents: recents, query: "rocket").last?.rows.first)
        #expect(row.nameHighlights == [2 ..< 8], "the rocket emoji is two UTF-16 units")
    }

    @Test func decomposedNamesMatchAComposedQuery() throws {
        let decomposed = "Cafe\u{301}"
        let recents = [RecentProjectItem(url: Fixture.url(decomposed), isAvailable: true)]
        let row = try #require(sections(recents: recents, query: "café").last?.rows.first)
        #expect(row.name == decomposed)
        #expect(row.nameHighlights == [0 ..< 5], "the accent's unit belongs to the matched character")
    }

    @Test func theHomeFolderMatchesByItsName() throws {
        let home = URL(filePath: NSHomeDirectory(), directoryHint: .isDirectory)
        let recents = [RecentProjectItem(url: home, isAvailable: true)]
        let row = try #require(sections(recents: recents, query: home.lastPathComponent).last?.rows.first)
        #expect(row.path == "~")
        #expect(!row.nameHighlights.isEmpty)
    }

    @Test func aPathHasNoTrailingSlash() throws {
        let row = try #require(sections().last?.rows.first)
        #expect(row.path == "/Developer/kite-site")
    }

    @Test(arguments: [
        ([ProjectSwitcherRow.Kind.open, .current, .recent], 0),
        ([.current, .recent, .missing], 1),
        ([.current, .missing], 1),
        ([.current], 0),
    ])
    func initialSelectionIsTheFirstRowThatIsNotCurrent(kinds: [ProjectSwitcherRow.Kind], expected: Int) {
        let rows = kinds.enumerated().map { index, kind in
            let url = Fixture.url("p\(index)")
            return switch kind {
            case .open: ProjectSwitcherRow(openItem: Fixture.item(url), isCurrent: false, shortcutSlot: nil)
            case .current: ProjectSwitcherRow(openItem: Fixture.item(url), isCurrent: true, shortcutSlot: nil)
            case .recent: ProjectSwitcherRow(recent: RecentProjectItem(url: url, isAvailable: true))
            case .missing: ProjectSwitcherRow(recent: RecentProjectItem(url: url, isAvailable: false))
            }
        }
        #expect(ProjectSwitcherList.initialSelection(in: rows)?.id == rows[expected].id)
    }
}
