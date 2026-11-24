import CoreKit
import Foundation
@testable import Kite
import Testing

/// Step 52 (DECISIONS 2026-11-24, "the branch is shown once, in the group header"): the header says
/// "project · branch", a header-less group's row keeps the branch on line 2, other rows show none, every row's
/// VoiceOver label still says it, and a line's text never yields width to the branch (`MenuBarLineSplit`).
struct MenuBarBranchPlacementTests {
    private static let start = ContinuousClock.now
    private static let moment = MenuBarMoment(instant: start, date: Date(timeIntervalSinceReferenceDate: 0))
    private static let harbor = URL(filePath: "/Developer/harbor", directoryHint: .isDirectory)
    private static let lantern = URL(filePath: "/Developer/lantern", directoryHint: .isDirectory)

    private static func tab(_ title: String) -> MenuBarTabFacts {
        MenuBarTabFacts(
            tabID: UUID(), title: title, agent: .claude, agentState: .idle, bellMarked: false,
            stateSince: nil, seenSince: nil
        )
    }

    /// harbor: two sessions on "feature/typed-settings" (header shown); lantern: one session named as its project
    /// (header left out), on "main".
    private static var snapshot: MenuBarSessionsSnapshot {
        MenuBarSessionsSnapshot(projects: [
            MenuBarProjectFacts(
                url: harbor, name: "harbor", branch: "feature/typed-settings",
                agentTabs: [tab("✳ fix the login"), tab("✳ review")]
            ),
            MenuBarProjectFacts(url: lantern, name: "lantern", branch: "main", agentTabs: [tab("✳ lantern")]),
        ], moment: moment)
    }

    @Test(arguments: [("en", "harbor · feature/typed-settings"), ("vi", "harbor · feature/typed-settings")])
    func theHeaderSaysProjectAndBranch(language: String, header: String) throws {
        let bundle = try LocalizationBundle.bundle(for: language)
        let locale = Locale(identifier: language)
        let group = try #require(Self.snapshot.groups.first)
        #expect(group.showsHeader)
        let branch = try #require(group.headerBranch)
        #expect(group.projectName + MenuBarRowText.headerSeparator(bundle: bundle, locale: locale) + branch == header)
    }

    @Test func onlyAHeaderlessGroupsRowShowsTheBranch() throws {
        let groups = Self.snapshot.groups
        let withHeader = try #require(groups.first)
        let headerless = try #require(groups.last)
        #expect(withHeader.rowBranch == nil, "the header shows it, so its rows show none")
        #expect(!headerless.showsHeader)
        #expect(headerless.headerBranch == nil)
        #expect(headerless.rowBranch == "main", "a header-less project keeps its branch on its row")
        let noRepository = MenuBarSessionsSnapshot(projects: [
            MenuBarProjectFacts(url: Self.harbor, name: "harbor", agentTabs: [Self.tab("✳ a"), Self.tab("✳ b")]),
        ], moment: Self.moment)
        #expect(noRepository.groups.first?.headerBranch == nil, "no repository: the header is the name alone")
    }

    @Test(arguments: [("en", "branch feature/typed-settings"), ("vi", "nhánh feature/typed-settings")])
    func everyRowsVoiceOverLabelKeepsTheBranch(language: String, part: String) throws {
        let bundle = try LocalizationBundle.bundle(for: language)
        let locale = Locale(identifier: language)
        let rows = try #require(Self.snapshot.groups.first).rows
        #expect(rows.count == 2)
        for row in rows {
            let label = MenuBarRowAccessibility.label(of: row, now: Self.start, bundle: bundle, locale: locale)
            #expect(label.hasSuffix(part), "\(label)")
        }
    }

    @Test func theTextGetsItsWholeWidthBeforeTheBranch() {
        let split = { (available: CGFloat, text: CGFloat, branch: CGFloat) in
            MenuBarLineSplit(
                available: available, mainIdeal: text, branchIdeal: branch, gap: 6, minWidth: 40, maxWidth: 96
            )
        }
        #expect(split(300, 150, 60) == MenuBarLineSplit.expected(main: 150, branch: 60), "both fit")
        #expect(split(300, 150, 200).branch == 96, "a long branch is cut at the cap")
        #expect(split(220, 150, 200) == MenuBarLineSplit.expected(main: 150, branch: 64), "cut to what is left")
        let crowded = split(180, 150, 200)
        #expect(crowded.main == 150, "the activity stays whole")
        #expect(!crowded.showsBranch, "24 pt left: hidden, not clipped to a letter")
        #expect(split(120, 150, 60) == MenuBarLineSplit.expected(main: 120, branch: 0), "only the line cuts the text")
        #expect(split(300, 150, 0).branch == 0, "no branch")
    }
}

private extension MenuBarLineSplit {
    static func expected(main: CGFloat, branch: CGFloat) -> MenuBarLineSplit {
        MenuBarLineSplit(
            available: main + 6 + branch,
            mainIdeal: main,
            branchIdeal: branch,
            gap: 6,
            minWidth: 0,
            maxWidth: .infinity
        )
    }
}
